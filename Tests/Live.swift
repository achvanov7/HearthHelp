import Cocoa
@main @MainActor struct DirectLive {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            let browser = Direct()
            do {
                let start = Date()
                let name = "Harold Warlock"
                let id = 43302132
                let example = Subject(identity:Identity(name:name, deckcode:"",archetype:name),deckID:id)
                var menu: GuruMenu?
                browser.onMenu = { menu = $0 }
                try await browser.connect(example:example,opponent:"PRIEST")
                print("Connected", -start.timeIntervalSinceNow)
                let entries = try await browser.listings(name)
                print("Public decks",entries.count)
                let code = entries.first { $0.id == id }?.code ?? ""
                let who = Identity(name:name,deckcode:code,archetype:name)
                let subject = try await browser.subject(who)
                print("Deck ID", subject.deckID as Any)
                let hand = Hand(deck:Deck(name:name,code:code),opponent:"PRIEST",ids:["JAIL_511","CATA_190h","JAIL_513"])
                let advice = try await Advice.lookup(hand,subject:subject,anyClass:false,fetch:browser.table)
                guard let st = advice.used.first else { exit(1) }
                print(st.scope,st.games,st.updated ?? "no timestamp",st.opponentClass)
                for card in advice.cards {
                    print(Card(card.id).name,card.evidence?.row as Any,card.evidence?.source.label ?? "—",card.call)
                }
                print("Elapsed", -start.timeIntervalSinceNow)
                guard st.opponentClass == "PRIEST",advice.rated > 0 else { exit(1) }
                guard let menu, let top = menu.ranks.first(where:{ $0.value == "top_legend" }) else {
                    print("Missing Top 1k option")
                    exit(1)
                }
                print("Options",menu.ranks.count,menu.periods.count)
                for period in [GuruOption.week,.latest] {
                    let selection = FilterSelection(rank:top,period:period)
                    let filters = try await browser.resolve(selection,hand:hand)
                    let filtered = try await browser.subject(who,filters:filters)
                    let result = try await Advice.lookup(hand,subject:filtered,anyClass:false,fetch:browser.table)
                    guard result.inspected.allSatisfy({ ($0.filters == filters || $0.filters == filters.bothPositions) && $0.opponentClass == "PRIEST" }) else { exit(1) }
                    print(filters.summary, "minimum", filters.minimum, result.rated,"rated cards")
                    for card in result.cards {
                        print(Card(card.id).name,card.evidence?.source.label ?? "—",card.evidence?.row.mulliganCount ?? 0,card.call)
                    }
                }
                let coinHand = Hand(deck:hand.deck,opponent:hand.opponent,ids:hand.ids + ["EX1_302"])
                let coin = try await browser.resolve(FilterSelection(rank:top,period:.latest),hand:coinHand)
                let group = Subject(identity:who,deckID:nil,filters:coin)
                let onCoin = try await browser.table(group,opponent:hand.opponent,exact:false)
                guard onCoin.filters.coin == true else { exit(1) }
                print(onCoin.filters.summary,onCoin.games,"games")
                exit(0)
            } catch { print("Failed", error);exit(1) }
        }
        app.run()
    }
}
