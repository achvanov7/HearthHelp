import Foundation

struct Stat: Decodable {
    let cardId: String?
    let dbfId: Int?
    let cardName: String?
    let mulliganImpact: Double?
    let mulliganCount: Int?

    func matches(_ card: Card) -> Bool {
        if let id = cardId, Card(id).base == card.base { return true }
        if let dbf = card.dbf, dbf == dbfId { return true }
        return cardName != nil && cardName == card.name
    }
    func usable(minimum:Int) -> Bool {
        mulliganImpact != nil && (mulliganCount ?? 0) >= minimum
    }
    func call(minimum:Int) -> String {
        guard usable(minimum:minimum), let impact = mulliganImpact else { return "Low data" }
        if impact >= 1 { return "Keep" }
        if impact <= -1 { return "Replace" }
        return "Flexible"
    }
}

struct Stats {
    let deckId: Int?
    let games: Int
    let updated: String?
    let opponentClass: String
    let rows: [Stat]
    var filters: GuruFilters = .standard
    var scope: String { deckId == nil ? "Archetype" : "Exact deck" }
    func row(_ id: String) -> Stat? {
        let card = Card(id)
        return rows.filter { $0.matches(card) }.max { ($0.mulliganCount ?? 0) < ($1.mulliganCount ?? 0) }
    }
    var label: String { scope + " · " + filters.position }
}

struct CardAdvice {
    struct Evidence {
        let source: Stats
        let row: Stat
        fileprivate let index: Int
        var usable: Bool { row.usable(minimum:source.filters.minimum) }
    }

    let id: String
    fileprivate(set) var evidence: Evidence?
    var call: String {
        guard let evidence else { return "No data" }
        return evidence.row.call(minimum:evidence.source.filters.minimum)
    }

    // Keep the first qualifying row. Otherwise show the largest available
    // sample from one table, without adding overlapping observations.
    fileprivate mutating func consider(_ source: Stats, index: Int) {
        guard evidence?.usable != true, let row = source.row(id) else { return }
        let candidate = Evidence(source:source,row:row,index:index)
        if let current = evidence, !candidate.usable,
           (row.mulliganCount ?? 0) <= (current.row.mulliganCount ?? 0) { return }
        evidence = candidate
    }
}

struct Advice {
    private(set) var cards: [CardAdvice]
    private(set) var inspected: [Stats] = []

    init(_ first: Stats, for hand: Hand) {
        cards = hand.ids.map { CardAdvice(id:$0) }
        add(first)
    }

    mutating func add(_ next: Stats) {
        if let first = inspected.first {
            guard first.opponentClass == next.opponentClass,
                  first.filters == next.filters ||
                  (first.filters.allowPooling && next.filters == first.filters.bothPositions) else { return }
        }
        for i in cards.indices { cards[i].consider(next,index:inspected.count) }
        inspected.append(next)
    }

    var used: [Stats] {
        let indices = Set(cards.compactMap { $0.evidence?.index })
        return inspected.indices.filter { indices.contains($0) }.map { inspected[$0] }
    }
    var rated: Int { cards.filter { $0.evidence?.usable == true }.count }
    var allOpponents: Bool { inspected.first?.opponentClass == "any" }

    @MainActor
    static func lookup(_ hand:Hand, subject:Subject, anyClass:Bool,
                       progress: (Advice) -> Void = { _ in },
                       fetch:(Subject,String,Bool) async throws -> Stats) async throws -> Advice {
        var candidates = [subject]
        if subject.filters.allowPooling && subject.filters.coin != nil {
            candidates.append(Subject(identity:subject.identity,deckID:subject.deckID,filters:subject.filters.bothPositions))
        }
        var classData: Advice?
        var lastError: Error?
        for opponent in anyClass ? [hand.opponent,"any"] : [hand.opponent] {
            var result: Advice?
            for candidate in candidates {
                let scopes = candidate.deckID != nil && opponent != "any" ? [true,false] : [false]
                for exact in scopes {
                    try Task.checkCancellation()
                    do {
                        let table = try await fetch(candidate,opponent,exact)
                        try Task.checkCancellation()
                        guard table.opponentClass == opponent, table.filters == candidate.filters,
                              table.deckId == (exact ? candidate.deckID : nil) else { throw GuruError.invalid }
                        if result == nil { result = Advice(table,for:hand) } else { result?.add(table) }
                        if let result {
                            let rated = result.rated
                            if rated == hand.ids.count { return result }
                            if rated > 0 { progress(result) }
                        }
                    } catch {
                        try Task.checkCancellation()
                        if error is CancellationError { throw error }
                        if let problem = error as? GuruError {
                            switch problem {
                            case .verify, .restricted:
                                if let partial = result ?? classData, partial.rated == 0, !partial.used.isEmpty {
                                    progress(partial)
                                }
                                throw problem
                            default: break
                            }
                        }
                        lastError = error
                    }
                }
            }
            if let result, result.rated > 0 {
                // Progress already delivered the usable cards. Preserve the failure
                // when the remaining requests could not complete the hand.
                if let lastError { throw lastError }
                return result
            }
            if opponent == hand.opponent {
                // Broaden the class only for an explicitly enabled, verified
                // low-sample result, never just because a request failed.
                guard let result else { throw lastError ?? GuruError.noData }
                classData = result
            }
        }
        if let lastError {
            if let classData, !classData.used.isEmpty { progress(classData) }
            throw lastError
        }
        if let classData, classData.inspected.contains(where:{ $0.games > 0 }) { return classData }
        throw GuruError.noData
    }
}

struct Identity: Decodable {
    let name: String
    let deckcode: String
    let archetype: String?
}

struct Subject {
    let identity: Identity
    let deckID: Int?
    var filters: GuruFilters = .standard
    func table(opponent: String, exact: Bool) -> URL {
        var params = ["format":"2", "rank":filters.rank.value, "period":filters.period.value, "show_counts":"yes",
                      "min_mull_count":"0","min_drawn_count":"0"]
        if let coin = filters.coin { params["player_has_coin"] = coin ? "yes" : "no" }
        if opponent != "any" { params["opponent_class"] = opponent }
        if exact, let id = deckID { params["deck_id"] = String(id) }
        else { params["archetype"] = identity.archetype }
        return Guru.url("https://www.hsguru.com/card-stats", params)
    }
    func link(for hand: Hand, exact: Bool = true, opponent:String? = nil) -> URL {
        var parts = URLComponents(url:table(opponent:opponent ?? hand.opponent,exact:exact),resolvingAgainstBaseURL:false)!
        parts.fragment = "hh=" + hand.ids.map { Card($0).name }.joined(separator: "|") + "&min=\(filters.minimum)" + (opponent == "any" ? "&all=1" : "")
        return parts.url!
    }
}

enum GuruError: Error, LocalizedError {
    case offline(Int), noPatch, noData, unknown, invalid, verify, timeout, restricted
    var errorDescription: String? {
        switch self {
        case .offline(let code): return "Deck identification failed (HTTP \(code))."
        case .noPatch: return "HSGuru lists no numbered patch. Choose another period."
        case .noData: return "No usable HSGuru sample for these filters."
        case .unknown: return "HSGuru couldn’t identify this deck’s archetype."
        case .invalid: return "Couldn’t verify HSGuru’s table or filters."
        case .verify: return "Choose Connect to verify HSGuru and resume."
        case .timeout: return "HSGuru’s table didn’t load in time."
        case .restricted: return "HSGuru restricted these filters."
        }
    }
}

actor Guru {
    private var identities = [String:(Date,Identity)]()
    static func url(_ root: String, _ args: [String:String]) -> URL {
        var components = URLComponents(string: root)!
        components.queryItems = args.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        // WebKit serializes apostrophes in HTTPS queries as %27 (e.g. C'Thun).
        // Match location.href so the reader can still reject stale pages by URL.
        components.percentEncodedQuery = components.percentEncodedQuery?
            .replacingOccurrences(of: "+", with: "%2B")
            .replacingOccurrences(of: "'", with: "%27")
        return components.url!
    }
    func identify(_ deck: Deck) async throws -> Identity {
        if let (date,value) = identities[deck.code], -date.timeIntervalSinceNow < 3600 { return value }
        guard Deck.standard(deck.code),
              let path = deck.code.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string:"https://api.hsguru.com/api/deck-info/" + path) else { throw GuruError.invalid }
        var request = URLRequest(url:url, timeoutInterval:7)
        request.setValue("application/json",forHTTPHeaderField:"Accept")
        let (data,response) = try await URLSession(configuration:.ephemeral).data(for:request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw GuruError.offline(status) }
        guard let result = try? JSONDecoder().decode(Identity.self,from:data) else { throw GuruError.invalid }
        guard let name = result.archetype, !name.isEmpty else { throw GuruError.unknown }
        identities[deck.code] = (Date(),result)
        return result
    }
}

// Values extracted from a single document, including the visible filter labels.
// Compare with the requested URL as well to avoid stale LiveView results.
struct GuruPage: Decodable {
    struct Entry: Decodable { let code: String; let id: Int }
    let url: URL
    let state: String
    let title: String?
    let filters: [String]?
    let games: Int?
    let updated: String?
    let rows: [Stat]?
    let decks: [Entry]?
    var menu: GuruMenu?

    func validated(subject: Subject, opponent: String, exact: Bool) throws -> Stats {
        let labels = filters ?? []
        let wanted = opponent == "any" ? "Opponent" : "VS " + className(opponent)
        let selected = subject.filters
        let category = exact ? "Deck" : "Archetype"
        guard url == subject.table(opponent:opponent,exact:exact),
              title?.contains(category + " Card Stats (Standard)") == true,
              exact ? subject.deckID != nil : title?.hasPrefix((subject.identity.archetype ?? "") + " ") == true,
              labels.contains(selected.period.label), labels.contains("Standard"), labels.contains(selected.rank.label),
              labels.contains(selected.positionLabel),
              labels.contains(wanted), labels.filter({$0.hasPrefix("VS ")}).count == (opponent == "any" ? 0 : 1),
              let games, games >= 0, let rows else { throw GuruError.invalid }
        if games > 0 && rows.isEmpty { throw GuruError.invalid }
        return Stats(deckId:exact ? subject.deckID : nil, games:games, updated:updated,
                     opponentClass:opponent, rows:rows, filters:selected)
    }
}
