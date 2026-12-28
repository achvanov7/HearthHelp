import Foundation

let classes = ["DEATHKNIGHT","DEMONHUNTER","DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"]
func className(_ id: String) -> String {
    ["DEATHKNIGHT":"Death Knight","DEMONHUNTER":"Demon Hunter"][id] ?? id.capitalized
}

struct Card {
    let id: String
    let name: String
    let dbf: Int?
    var base: String { id.hasPrefix("CORE_") ? String(id.dropFirst(5)) : id }

    static let catalog: [String: [Any]] = {
        guard let url = Bundle.main.url(forResource: "cards", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let cards = try? JSONSerialization.jsonObject(with: data) as? [String: [Any]] else { return [:] }
        return cards
    }()
    init(_ id: String) {
        self.id = id
        name = Self.catalog[id]?.first as? String ?? id
        dbf = Self.catalog[id]?.last as? Int
    }
}

struct Deck: Equatable {
    let name: String
    let code: String
    static let example = Deck(name: "Quest Priest", code: "AAECAa0GBKiWB7DfB9zgB4XrBw2FnwTFlAfkngfSrwebvweyxQevyQeT3wfV4AfZ4Af04Afo8Qfh+gcAAA==")
    static func standard(_ code: String) -> Bool {
        guard code.count < 4096, let data = Data(base64Encoded: code), data.count > 8 else { return false }
        return data.starts(with: [0,1,2,1])
    }
}

struct Hand: Equatable {
    let deck: Deck
    let opponent: String
    let ids: [String]
    static let example = Hand(deck: .example, opponent: "MAGE", ids: ["JAIL_912","BE_220","CORE_CS2_004"])
}

private extension String {
    func field(_ key: String) -> String? {
        guard let r = range(of: key) else { return nil }
        return String(self[r.upperBound...].prefix { !$0.isWhitespace && $0 != "]" })
    }
}

struct DeckLog {
    private var stage = 0
    private var title = ""
    var selected: Deck?
    mutating func read(_ line: String) {
        if line.contains("Finding Game With Deck:") || line.contains("Starting Arena Game With Deck:") {
            selected = nil
            stage = line.contains("Finding Game") ? 1 : 0
        } else if stage == 1, let range = line.range(of: "### ") {
            title = String(line[range.upperBound...])
            stage = 2
        } else if stage == 2, line.contains("# Deck ID:") {
            stage = 3
        } else if stage == 3 {
            stage = 0
            if let raw = line.split(separator: " ").last, Deck.standard(String(raw)) {
                selected = Deck(name: title, code: String(raw))
            }
        }
    }
}

enum Event { case clear, offer(Hand) }

// Only the local player's choices can be joined with revealed entity IDs.
// Opponent entity names, player names and account identifiers are never needed.
struct GameLog {
    private var active = false
    private var ranked = false
    private var standard = false
    private var hero = false
    private var controller = ""
    private var heroes = [String:String]()
    private var revealed = [String:String]()
    private var expecting = 0
    private var choices = [String]()
    private var offered = false
    private var player = ""

    static func startsGame(_ line: String) -> Bool {
        line.contains("GameState.DebugPrintPower() - CREATE_GAME")
    }

    mutating func read(_ line: String, deck: Deck?) -> Event? {
        if Self.startsGame(line) {
            self = GameLog()
            active = true
            return .clear
        }
        guard active, line.contains("GameState.") else { return nil }
        if line.contains("GameState.SendChoices()") && line.contains("ChoiceType=MULLIGAN")
            || line.contains("tag=STEP value=MAIN_") || line.contains("tag=STATE value=COMPLETE") {
            active = false
            return .clear
        }
        guard !offered else { return nil }
        if line.contains("GameType=") { ranked = line.field("GameType=") == "GT_RANKED" }
        if line.contains("FormatType=") { standard = line.field("FormatType=") == "FT_STANDARD" }
        if line.contains("FULL_ENTITY") || line.contains("SHOW_ENTITY") {
            hero = false
            controller = ""
            if let id = line.field("Updating Entity=") ?? line.field("Creating ID="),
               let card = line.field("CardID="), !card.isEmpty {
                revealed[id] = card
            }
        } else if let value = line.field("tag=CONTROLLER value=") { controller = value }
        else if let value = line.field("tag=CARDTYPE value=") { hero = value == "HERO" }
        else if hero, let value = line.field("tag=CLASS value="), classes.contains(value) {
            heroes[controller] = value
            hero = false
        }
        guard ranked, standard, let deck, line.contains("GameState.DebugPrintEntityChoices()") else { return nil }
        if line.contains("ChoiceType=") {
            choices = []
            expecting = line.contains("ChoiceType=MULLIGAN") ? Int(line.field("CountMax=") ?? "") ?? 0 : 0
        } else if expecting > 0, line.contains("Entities["), let id = line.field(" id="),
                  let owner = line.field("player=") {
            if choices.isEmpty { player = owner }
            guard player == owner else { expecting = 0; return nil }
            choices.append(id)
            guard choices.count == expecting else { return nil }
            expecting = 0
            // The fifth entity in a normal second-player offer is the unreplaceable Coin.
            let cards = choices.prefix(choices.count == 5 ? 4 : choices.count).compactMap { revealed[$0] }
            if cards.count == min(choices.count,4), (3...4).contains(cards.count),
               let opponent = heroes[player == "1" ? "2" : "1"] {
                offered = true
                return .offer(Hand(deck: deck, opponent: opponent, ids: cards))
            }
        }
        return nil
    }
}

struct Tail {
    private var offset: UInt64 = 0
    private var partial = Data()
    private var inode: UInt64?
    mutating func read(_ url: URL, skipExisting: Bool = false, onReset: () -> Void = {}, _ process: (String) -> Void) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? UInt64 else { return }
        let current = attrs[.systemFileNumber] as? UInt64
        if current != inode || size < offset {
            onReset()
            partial.removeAll()
            offset = 0
            inode = current
        }
        if skipExisting { offset = size; return }
        guard size > offset, let input = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? input.close() }
        do {
            try input.seek(toOffset: offset)
            while let block = try input.read(upToCount: 256*1024), !block.isEmpty {
                offset += UInt64(block.count)
                partial.append(block)
                if let nl = partial.lastIndex(of: 10) {
                    for row in partial[...nl].split(separator: 10) {
                        process(String(decoding: row, as: UTF8.self).trimmingCharacters(in: .newlines))
                    }
                    partial = Data(partial.suffix(from: nl+1))
                }
            }
        } catch { return }
    }
}

/// The two files can be flushed in different batches. A later queue entry
/// must never change which deck belonged to an earlier CREATE_GAME.
final class LogSession {
    let directory: URL
    private let startHour: Int
    private var decks = DeckLog(), game = GameLog()
    private var deckTail = Tail(), powerTail = Tail()
    private var selections: [(time:String, deck:Deck?)] = []
    private var gameStart: String?
    private var currentDeck: Deck?

    init(_ directory: URL) {
        self.directory = directory
        startHour = Int(directory.lastPathComponent.split(separator:"_").suffix(3).first ?? "0") ?? 0
    }

    private func time(_ line: String) -> String {
        // The logs contain local time but no date. Hours after midnight
        // sort after the evening in which the session began.
        let stamp = line.dropFirst(2).prefix(16)
        return ((Int(stamp.prefix(2)) ?? 0) < startHour ? "1" : "0") + stamp
    }

    @discardableResult
    func poll(skipExisting: Bool = false, _ receive: (String, Event?) -> Void) -> Bool {
        let deckFile = directory.appendingPathComponent("Decks.log")
        let powerFile = directory.appendingPathComponent("Power.log")
        deckTail.read(deckFile,onReset:{
            decks = DeckLog()
            selections.removeAll()
        }) { line in
            let previous = decks.selected
            decks.read(line)
            guard decks.selected != previous else { return }
            let stamp = time(line)
            selections.append((stamp,decks.selected))
            if let gameStart, stamp <= gameStart { currentDeck = decks.selected }
        }
        powerTail.read(powerFile,skipExisting:skipExisting,onReset:{
            game = GameLog()
            gameStart = nil
            currentDeck = nil
        }) { line in
            if GameLog.startsGame(line) {
                let stamp = time(line)
                gameStart = stamp
                currentDeck = selections.last { $0.time <= stamp }?.deck
            }
            receive(line,game.read(line,deck:currentDeck))
        }
        return FileManager.default.isReadableFile(atPath:powerFile.path)
            && FileManager.default.isReadableFile(atPath:deckFile.path)
    }
}

final class Monitor {
    static let logs = URL(fileURLWithPath: "/Applications/Hearthstone/Logs")
    static func sessions(_ root: URL) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("Hearthstone_") }.sorted { $0.path < $1.path }
    }
    private let root: URL
    init(root: URL = Monitor.logs) { self.root = root }
    private var session: LogSession?

    func poll(_ receive: (Event) -> Void) -> Bool {
        guard let dir = Self.sessions(root).last else { return false }
        let skip = session == nil
        if dir != session?.directory {
            session = LogSession(dir)
            receive(.clear)
        }
        guard let session else { return false }
        return session.poll(skipExisting:skip) { _, event in
            if let event { receive(event) }
        }
    }
}
