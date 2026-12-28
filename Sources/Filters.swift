import Foundation

struct GuruOption: Codable, Hashable {
    let value: String
    let label: String

    init(_ value: String, _ label: String) {
        self.value = value
        self.label = label
    }

    static let all = GuruOption("all","All")
    static let week = GuruOption("past_week","Past Week")
    // Local preference only. Resolve to a real HSGuru period before building a URL.
    static let latest = GuruOption("@latest","Latest patch")

    var title: String {
        if self == .all { return "All ranks" }
        if value.hasPrefix("patch_") { return "Patch " + label }
        return label
    }
}

struct GuruMenu: Codable, Equatable {
    let ranks: [GuruOption]
    let periods: [GuruOption]

    // Stable choices for first launch. Numbered patches and balance changes
    // come from HSGuru, since the available set changes throughout a season.
    static let initial = GuruMenu(
        ranks:[.init("top_legend","Top 1k"),.init("top_5k","Top 5k"),.init("legend","Legend"),
               .init("diamond_4to1","Diamond 4-1"),.init("diamond_to_legend","Diamond-Legend"),
               .init("bronze_plat","Bronze-Platinum"),.all],
        periods:[.init("past_3_hours","Past 3 Hours"),.init("past_6_hours","Past 6 Hours"),
                 .init("past_day","Past Day"),.init("past_3_days","Past 3 Days"),.week,
                 .init("past_2_weeks","Past 2 Weeks"),.init("past_30_days","Past 30 days")])

    var latestPatch: GuruOption? {
        periods.filter { $0.value.range(of:#"^patch_[0-9]+(\.[0-9]+)+$"#, options:.regularExpression) != nil }
            .max { $0.value.compare($1.value,options:.numeric) == .orderedAscending }
    }
}

// Preferences are resolved once per offer. All sources and browser links
// then use the same immutable filters, even across an HSGuru menu refresh.
struct FilterSelection: Codable, Equatable {
    var rank: GuruOption = .all
    var period: GuruOption = .week
    enum Position: String, Codable, CaseIterable {
        case automatic = "Auto"
        case matched = "My position"
        case both = "Both"
    }
    var position: Position = .automatic
    private(set) var minimumByRank: [String:Int] = [:]

    static let range = 1...1000
    var minimum: Int {
        get { minimumByRank[rank.value] ?? (rank.value == "top_legend" ? 50 : 200) }
        set { minimumByRank[rank.value] = min(Self.range.upperBound, max(Self.range.lowerBound,newValue)) }
    }

    func resolve(menu: GuruMenu, hand: Hand) throws -> GuruFilters {
        let chosen = period == .latest ? menu.latestPatch : period
        guard let chosen else { throw GuruError.noPatch }
        return GuruFilters(rank:rank,period:chosen,coin:position == .both ? nil : hand.ids.count == 4,
                           minimum:minimum,allowPooling:position == .automatic)
    }
}

extension FilterSelection {
    // Version 1.3 saved rank and period alongside a matchPosition checkbox.
    // Start in Auto on upgrade without resetting the saved HSGuru selections.
    init(from decoder:Decoder) throws {
        let values = try decoder.container(keyedBy:CodingKeys.self)
        rank = try values.decode(GuruOption.self,forKey:.rank)
        period = try values.decode(GuruOption.self,forKey:.period)
        position = try values.decodeIfPresent(Position.self,forKey:.position) ?? .automatic
        minimumByRank = try values.decodeIfPresent([String:Int].self,forKey:.minimumByRank)?
            .filter { Self.range.contains($0.value) } ?? [:]
    }
}

struct GuruFilters: Equatable {
    let rank: GuruOption
    let period: GuruOption
    let coin: Bool?
    var minimum = 200
    var allowPooling = false

    var bothPositions: GuruFilters {
        GuruFilters(rank:rank,period:period,coin:nil,minimum:minimum)
    }
    var position: String { coin.map { $0 ? "On Coin" : "Going First" } ?? "Both positions" }

    static let standard = GuruFilters(rank:.all,period:.week,coin:nil)
    var summary: String {
        [rank.title, period.title, coin.map { $0 ? "On Coin" : "Going First" }].compactMap { $0 }.joined(separator:" · ")
    }
    var positionLabel: String { coin.map { $0 ? "On Coin" : "Going First" } ?? "Coin?" }

    func listing(_ name: String) -> URL {
        Guru.url("https://www.hsguru.com/decks",["format":"2","rank":rank.value,"period":period.value,
            "min_games":String(min(200,minimum)),"order_by":"total","player_deck_archetype[]":name])
    }
}
