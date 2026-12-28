import Foundation
import CoreGraphics

@main struct Checks {
    @MainActor static func main() async throws {
        precondition(Deck.standard(Deck.example.code))
        precondition(!Deck.standard("AAEBAcde12345678"))
        var decks = DeckLog()
        for l in ["Finding Game With Deck:", "### local", "# Deck ID: 88", Deck.example.code] {
            decks.read(l)
        }
        precondition(decks.selected?.code == Deck.example.code)
        for l in ["Finished Editing Deck:", "### edited", "# Deck ID: 88", "AAEBAcde12345678"] {
            decks.read(l)
        }
        precondition(decks.selected?.name == "local")
        decks.read("Starting Arena Game With Deck:")
        precondition(decks.selected == nil)

        for mode in ["GT_RANKED","GT_TAVERNBRAWL","GT_CASUAL"] {
            for format in ["FT_STANDARD","FT_WILD"] {
                var game = GameLog()
                let lines = ["CREATE_GAME", "FULL_ENTITY - Creating ID=72 CardID=HERO_01",
                             "tag=CONTROLLER value=1","tag=CARDTYPE value=HERO","tag=CLASS value=WARRIOR",
                             "FULL_ENTITY - Creating ID=74 CardID=HERO_10bc",
                             "tag=CONTROLLER value=2","tag=CARDTYPE value=HERO","tag=CLASS value=DEMONHUNTER",
                             "SHOW_ENTITY - Updating Entity=20 CardID=A",
                             "SHOW_ENTITY - Updating Entity=21 CardID=A",
                             "SHOW_ENTITY - Updating Entity=22 CardID=B",
                             "SHOW_ENTITY - Updating Entity=23 CardID=C"]
                var log = lines.map { "GameState.DebugPrintPower() - " + $0 }
                log.append("GameState.DebugPrintGame() - GameType=" + mode)
                log.append("GameState.DebugPrintGame() - FormatType=" + format)
                for owner in [1,2] {
                    let count = owner == 1 ? 3 : 5
                    log.append("GameState.DebugPrintEntityChoices() - id=1 ChoiceType=MULLIGAN CountMax=\(count)")
                    for i in 0..<count {
                        log.append("GameState.DebugPrintEntityChoices() - Entities[\(i)]=[entityName=UNKNOWN id=\(owner*10+i) zone=DECK player=\(owner)]")
                    }
                }
                var hands = [Hand]()
                for line in log {
                    if case .offer(let h) = game.read(line,deck:.example) { hands.append(h) }
                }
                if format == "FT_STANDARD" && mode == "GT_RANKED" {
                    precondition(hands == [Hand(deck:.example,opponent:"WARRIOR",ids:["A","A","B","C"])])
                } else { precondition(hands.isEmpty) }
                guard case .clear = game.read("GameState.SendChoices() - id=2 ChoiceType=MULLIGAN",deck:.example)
                else { fatalError("Expected to hide the overlay") }
            }
        }
        func stat(_ impact: Double?,_ n: Int) -> Stat {
            Stat(cardId:"CS2_004",dbfId:nil,cardName:"Power Word: Shield",mulliganImpact:impact,mulliganCount:n)
        }
        precondition(stat(1,200).call(minimum:200) == "Keep")
        precondition(stat(-1,300).call(minimum:200) == "Replace")
        precondition(stat(0,500).call(minimum:200) == "Flexible")
        precondition(stat(25,199).call(minimum:200) == "Low data")
        precondition(stat(nil,500).call(minimum:200) == "Low data")
        precondition(stat(2,555).matches(Card("CORE_CS2_004")))
        precondition(!stat(2,555).matches(Card("BE_220")))
        let subject = Subject(identity:Identity(name:"Quest Priest",deckcode:Deck.example.code,archetype:"Quest Priest"),deckID:12)
        let target = subject.table(opponent:"MAGE",exact:true)
        precondition(target.host == "www.hsguru.com" && target.absoluteString.contains("opponent_class=MAGE"))
        precondition(target.absoluteString.contains("period=past_week") && !target.absoluteString.contains("AAEC"))
        let page = GuruPage(url:target,state:"table",title:"Quest Priest Deck Card Stats (Standard)",
                            filters:["Past Week","Standard","All","VS Mage","Coin?"],games:3000,updated:"1 hour ago",
                            rows:[stat(2,400)],decks:nil)
        let exact = try page.validated(subject:subject,opponent:"MAGE",exact:true)
        precondition((try? page.validated(subject:subject,opponent:"PRIEST",exact:true)) == nil)
        precondition((try? page.validated(subject:subject,opponent:"MAGE",exact:false)) == nil)
        let wrong = GuruPage(url:target,state:"table",title:page.title,filters:["Past Week","Standard","All","VS Priest","Coin?"],
                             games:3000,updated:nil,rows:[stat(2,400)],decks:nil)
        precondition((try? wrong.validated(subject:subject,opponent:"MAGE",exact:true)) == nil)
        let second = Stat(cardId:"BE_220",dbfId:nil,cardName:"Entropic Rift",mulliganImpact:-3,mulliganCount:999)
        let group = Stats(deckId:nil,games:7500,updated:nil,opponentClass:"MAGE",rows:[stat(-3,800),second])
        var mix = Advice(exact)
        mix.add(group)
        precondition(mix.source("CORE_CS2_004").row("CORE_CS2_004")?.call(minimum:200) == "Keep")
        precondition(mix.source("BE_220").row("BE_220")?.call(minimum:200) == "Replace")
        let other = Stats(deckId:nil,games:8500,updated:nil,opponentClass:"any",rows:[second])
        mix.add(other)
        precondition(mix.tables.count == 2)
        precondition(Advice(group).source("BE_220").deckId == nil)
        let top = GuruOption("top_legend","Top 1k")
        let patch = GuruOption("patch_37.10","37.10")
        let menu = GuruMenu(ranks:[.all,top], periods:[.init("balance","Balance"),.init("patch_37.2","37.2"),patch,.week])
        let chosen = FilterSelection(rank:top,period:.latest)
        precondition((try? chosen.resolve(menu:.initial,hand:.example)) == nil)
        let first = Hand(deck:.example,opponent:"MAGE",ids:["CORE_CS2_004","BE_220","BE_220"])
        let withCoin = Hand(deck:.example,opponent:"MAGE",ids:first.ids+["BE_220"])
        let filters = try chosen.resolve(menu:menu,hand:first)
        precondition(filters.period == patch && filters.coin == false)
        let coinFilters = try chosen.resolve(menu:menu,hand:withCoin)
        precondition(coinFilters.coin == true)
        let narrow = Subject(identity:subject.identity,deckID:12,filters:filters)
        for url in [narrow.table(opponent:"MAGE",exact:true),narrow.table(opponent:"any",exact:false),
                    narrow.link(for:first),narrow.link(for:first,exact:false),filters.listing("Quest Priest")] {
            let q = URLComponents(url:url,resolvingAgainstBaseURL:false)!.queryItems!
            precondition(q.contains(URLQueryItem(name:"rank",value:"top_legend")))
            precondition(q.contains(URLQueryItem(name:"period",value:"patch_37.10")))
            if url.path == "/card-stats" { precondition(q.contains(URLQueryItem(name:"player_has_coin",value:"no"))) }
        }
        func filteredPage(_ rank:String, _ period:String, _ position:String) -> GuruPage {
            GuruPage(url:narrow.table(opponent:"MAGE",exact:true),state:"table",title:page.title,
                     filters:[period,"Standard",rank,"VS Mage",position],games:600,updated:nil,
                     rows:[stat(2,201)],decks:nil)
        }
        let filtered = try filteredPage("Top 1k","37.10","Going First").validated(subject:narrow,opponent:"MAGE",exact:true)
        var different = Advice(filtered)
        different.add(group)
        precondition(filtered.filters == filters && different.tables.count == 1)
        for bad in [filteredPage("All","37.10","Going First"),filteredPage("Top 1k","Past Week","Going First"),
                    filteredPage("Top 1k","37.10","On Coin")] {
            precondition((try? bad.validated(subject:narrow,opponent:"MAGE",exact:true)) == nil)
        }
        let legacy = #"{"rank":{"value":"top_legend","label":"Top 1k"},"period":{"value":"past_week","label":"Past Week"},"matchPosition":false}"#
        var migrated = try JSONDecoder().decode(FilterSelection.self,from:Data(legacy.utf8))
        precondition(migrated.rank == top && migrated.position == .automatic && migrated.minimum == 50)
        migrated.minimum = 37
        migrated.rank = .all
        precondition(migrated.minimum == 200)
        migrated.rank = top
        precondition(migrated.minimum == 37)
        migrated.minimum = 0
        precondition(migrated.minimum == 1)
        migrated.minimum = 4000
        precondition(migrated.minimum == 1000)
        precondition(stat(2,49).call(minimum:50) == "Low data" && stat(2,50).call(minimum:50) == "Keep")
        precondition(stat(nil,50).call(minimum:50) == "Low data")
        precondition(narrow.link(for:first).fragment?.hasSuffix("&min=50") == true)

        var requests = [String]()
        var progress = [Int]()
        let auto = try await Advice.lookup(first,subject:narrow,anyClass:true,progress:{ progress.append($0.rated(first)) }) { q, opponent, isDeck in
            precondition(opponent == "MAGE" && q.filters.rank == top && q.filters.period == patch)
            requests.append(q.filters.position + (isDeck ? " deck" : " group"))
            let values = q.filters.coin != nil ? [stat(2,50)] : [stat(-3,90),second]
            return Stats(deckId:isDeck ? q.deckID : nil,games:900,updated:nil,opponentClass:opponent,rows:values,filters:q.filters)
        }
        precondition(requests == ["Going First deck","Going First group","Both positions deck"])
        precondition(progress.first == 1 && auto.rated(first) == 3)
        precondition(auto.call("CORE_CS2_004") == "Keep" && auto.source("CORE_CS2_004").filters.coin == false)
        precondition(auto.call("BE_220") == "Replace" && auto.source("BE_220").filters.coin == nil)
        precondition(auto.used(first).count == 2)
        for mode in FilterSelection.Position.allCases {
            var preference = chosen
            preference.position = mode
            let resolved = try preference.resolve(menu:menu,hand:withCoin)
            let query = Subject(identity:subject.identity,deckID:nil,filters:resolved)
            var positions = [Bool?]()
            let result = try await Advice.lookup(withCoin,subject:query,anyClass:false) { q, opponent, isDeck in
                precondition(!isDeck && opponent == "MAGE")
                positions.append(q.filters.coin)
                return Stats(deckId:nil,games:200,updated:nil,opponentClass:opponent,rows:[stat(4,49)],filters:q.filters)
            }
            precondition(result.rated(withCoin) == 0 && result.call("CORE_CS2_004") == "Low data")
            precondition(positions == (mode == .automatic ? [true,nil] : mode == .matched ? [true] : [nil]))
        }
        let all = try await Advice.lookup(first,subject:narrow,anyClass:true) { q, opponent, isDeck in
            let rows = opponent == "any" && q.filters.coin == nil ? [stat(1,80),second] : []
            return Stats(deckId:isDeck ? q.deckID : nil,games:300,updated:nil,opponentClass:opponent,rows:rows,filters:q.filters)
        }
        precondition(all.source("BE_220").opponentClass == "any" && all.rated(first) == 3)
        let partial = try await Advice.lookup(first,subject:narrow,anyClass:false) { q, opponent, isDeck in
            if q.filters.coin == nil { throw GuruError.timeout }
            return Stats(deckId:isDeck ? q.deckID : nil,games:900,updated:nil,opponentClass:opponent,rows:[stat(2,55)],filters:q.filters)
        }
        precondition(partial.rated(first) == 1)
        print("Per-rank minimums, automatic fallback, mixed sources and strict positions passed")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try Data("first\npart".utf8).write(to:root)
        var tail = Tail(), entries = [String]()
        tail.read(root) { entries.append($0) }
        precondition(entries == ["first"])
        let f = try FileHandle(forWritingTo:root)
        try f.seekToEnd()
        try f.write(contentsOf: Data("ial\n".utf8))
        try f.close()
        tail.read(root) { entries.append($0) }
        try Data("new\n".utf8).write(to:root)
        tail.read(root) { entries.append($0) }
        precondition(entries == ["first","partial","new"])
        try FileManager.default.removeItem(at:root)
        let field = Placement.playfield(quartz:CGRect(x:0,y:33,width:1512,height:868),desktopTop:982,
                                        fullScreen:false,resolution:CGSize(width:3024,height:1692))
        precondition(field == CGRect(x:0,y:81,width:1512,height:846))
        let secondMonitor = Placement.playfield(quartz:CGRect(x:-1920,y:-100,width:1920,height:1080),
                                                 desktopTop:982,fullScreen:true,resolution:nil)
        precondition(secondMonitor == CGRect(x:-1920,y:2,width:1920,height:1080))
        for size in [field.size,secondMonitor.size,CGSize(width:1024,height:768),
                     CGSize(width:3440,height:1440),CGSize(width:800,height:450)] {
            for count in [3,4] {
                for placement in [Placement(),Placement(heightOffset:-7,spread:0.8,labelScale:1.25),
                                  Placement(heightOffset:7,spread:1.2,labelScale:0.8)] {
                    let boxes = placement.slots(in:size,count:count)
                    precondition(boxes.count == count)
                    precondition(abs(boxes[0].midX + boxes[count-1].midX - size.width) < 1.1)
                    for i in boxes.indices {
                        precondition(CGRect(origin:.zero,size:size).contains(boxes[i]))
                        precondition(boxes[i].minY == boxes[0].minY)
                        if i > 0 { precondition(boxes[i-1].maxX < boxes[i].minX) }
                    }
                }
            }
        }
        precondition(Placement().slots(in:field.size,count:5).isEmpty)
        print("Game, source selection, ratings, log rotation and placement checks passed")
    }
}
