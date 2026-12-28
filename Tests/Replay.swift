import Foundation

@main struct Replay {
    static func main() throws {
        var n = 0, games = 0, total = 0, ordered = 0
        for dir in Monitor.sessions(Monitor.logs) {
            var decks = DeckLog(), game = GameLog(), deckTail = Tail(), powerTail = Tail()
            var queued: [(String, Deck?)] = []
            // Sort relative to the start of the session, even if it spans midnight.
            let startHour = Int(dir.lastPathComponent.split(separator:"_").suffix(3).first ?? "0") ?? 0
            func time(_ line: String) -> String {
                let stamp = line.dropFirst(2).prefix(16)
                return ((Int(stamp.prefix(2)) ?? 0) < startHour ? "1" : "0") + stamp
            }
            deckTail.read(dir.appendingPathComponent("Decks.log")) { line in
                decks.read(line)
                queued.append((time(line), decks.selected))
            }
            var deck: Deck?, ranked = false, standard = false, showing = false, choices = false
            var ids = [String:String](), slots = [String:Int]()
            powerTail.read(dir.appendingPathComponent("Power.log")) { line in
                if line.contains("GameState.DebugPrintPower() - CREATE_GAME") {
                    total += 1
                    deck = queued.last { $0.0 <= time(line) }?.1
                    ranked = false
                    standard = false
                    choices = false
                    ids = [:]
                    slots = [:]
                }
                if line.contains("GameType=GT_RANKED") { ranked = true }
                if line.contains("FormatType=FT_STANDARD") { standard = true }
                // A reconnect also emits CREATE_GAME, but has no mulligan to show.
                if ranked && standard && !choices && line.contains("ChoiceType=MULLIGAN CountMin=") {
                    games += 1
                    choices = true
                }
                if !choices && line.contains("GameState.DebugPrintPower()") {
                    if let split = line.range(of:"SHOW_ENTITY - Updating Entity=") {
                        let parts = line[split.upperBound...].components(separatedBy:" CardID=")
                        if parts.count == 2 { ids[parts[0]] = parts[1].trimmingCharacters(in:.whitespaces) }
                    }
                    if line.contains(" tag=ZONE_POSITION value="), let split = line.range(of:"TAG_CHANGE Entity=") {
                        let parts = line[split.upperBound...].components(separatedBy:" tag=ZONE_POSITION value=")
                        if parts.count == 2 { slots[parts[0]] = Int(parts[1].trimmingCharacters(in:.whitespaces)) }
                    }
                }
                if let e = game.read(line, deck: deck) {
                    switch e {
                    case .clear: showing = false
                    case .offer(let h):
                        precondition(ranked && standard && !showing)
                        precondition(h.ids.allSatisfy { !$0.contains("COIN") })
                        let byPosition = ids.keys.filter { (1...h.ids.count).contains(slots[$0] ?? 0) }
                            .sorted { slots[$0]! < slots[$1]! }.compactMap { ids[$0] }
                        if byPosition.count == h.ids.count {
                            precondition(h.ids == byPosition, "Hand order differs from zone positions")
                            ordered += 1
                        }
                        showing = true
                        n += 1
                        print(n,h.opponent,h.ids.count,h.ids.allSatisfy { Card($0).dbf != nil })
                    }
                }
                if line.contains("GameState.SendChoices()") { precondition(!showing) }
            }
        }
        print("\(n) opening hands in \(games) Standard ranked mulligans out of \(total) game starts and reconnects, \(ordered) hand orders verified")
        precondition(n == games && n > 0)
    }
}
