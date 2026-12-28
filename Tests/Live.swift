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
                let advice = try await browser.advice(hand,subject:subject,anyClass:false)
                let st = advice.used(hand)[0]
                print(st.scope,st.games,st.updated ?? "no timestamp",st.opponentClass)
                for id in hand.ids {
                    print(Card(id).name, st.row(id) as Any, advice.source(id).label, advice.call(id))
                }
                print("Elapsed", -start.timeIntervalSinceNow)
                guard st.opponentClass == "PRIEST",advice.rated(hand) > 0 else { exit(1) }
                guard let menu, let top = menu.ranks.first(where:{ $0.value == "top_legend" }) else {
                    print("Missing Top 1k option")
                    exit(1)
                }
                print("Options",menu.ranks.count,menu.periods.count)
                for period in [GuruOption.week,.latest] {
                    let selection = FilterSelection(rank:top,period:period)
                    let filters = try await browser.resolve(selection,hand:hand)
                    let filtered = try await browser.subject(who,filters:filters)
                    let result = try await browser.advice(hand,subject:filtered,anyClass:false)
                    guard result.used(hand).allSatisfy({ ($0.filters == filters || $0.filters == filters.bothPositions) && $0.opponentClass == "PRIEST" }) else { exit(1) }
                    print(filters.summary, "minimum", filters.minimum, result.rated(hand),"rated cards")
                    for id in hand.ids {
                        let source = result.source(id)
                        print(Card(id).name,source.label,source.row(id)?.mulliganCount ?? 0,result.call(id))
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
