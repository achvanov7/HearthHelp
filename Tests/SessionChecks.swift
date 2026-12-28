import Foundation

func checkSessions() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let dir = root.appendingPathComponent("Hearthstone_2026_12_27_23_57_00")
    let fm = FileManager.default
    try fm.createDirectory(at:dir,withIntermediateDirectories:true)
    defer { try? fm.removeItem(at:root) }
    func selection(_ time: String, _ name: String) -> String {
        ["Finding Game With Deck:", "### " + name, "# Deck ID: 1", Deck.example.code]
            .map { "I " + time + ".0000000 " + $0 + "\n" }.joined()
    }
    func power(_ time: String, _ lines: [String]) -> String {
        lines.map { "D " + time + ".0000000 GameState." + $0 + "\n" }.joined()
    }
    let start = power("23:59:00",["DebugPrintPower() - CREATE_GAME"])
    let choices = [
        "DebugPrintGame() - GameType=GT_RANKED", "DebugPrintGame() - FormatType=FT_STANDARD",
        "DebugPrintPower() - tag=CONTROLLER value=2","DebugPrintPower() - tag=CARDTYPE value=HERO",
        "DebugPrintPower() - tag=CLASS value=MAGE",
        "DebugPrintPower() - SHOW_ENTITY - Updating Entity=1 CardID=A",
        "DebugPrintPower() - SHOW_ENTITY - Updating Entity=2 CardID=B",
        "DebugPrintPower() - SHOW_ENTITY - Updating Entity=3 CardID=C",
        "DebugPrintEntityChoices() - ChoiceType=MULLIGAN CountMax=3"
    ] + (1...3).map { "DebugPrintEntityChoices() - Entities[\($0)]=[ id=\($0) player=1]" }
    let offer = power("00:01:00",choices)
    func append(_ body: String, to file: URL) throws {
        let handle = try FileHandle(forWritingTo:file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf:Data(body.utf8))
    }
    let decks = dir.appendingPathComponent("Decks.log")
    let log = dir.appendingPathComponent("Power.log")
    for batched in [true,false] {
        let monitor = Monitor(root:root)
        var names = [String]()
        func receive(_ event: Event) {
            if case .offer(let hand) = event { names.append(hand.deck.name) }
        }
        try Data(selection("23:58:00","A").utf8).write(to:decks)
        try Data((start+offer).utf8).write(to:log)
        precondition(monitor.poll(receive) && names.isEmpty) // ignore pre-launch hands
        try append(start,to:log)
        if !batched { precondition(monitor.poll(receive)) }
        try append(selection("00:00:00","B"),to:decks)
        try append(offer,to:log)
        precondition(monitor.poll(receive) && names == ["A"])
        try append(power("00:02:00",["DebugPrintPower() - CREATE_GAME"])+power("00:02:01",choices),to:log)
        precondition(monitor.poll(receive) && names == ["A","B"])
        let next = root.appendingPathComponent("Hearthstone_2026_12_28_08_00_00")
        try fm.createDirectory(at:next,withIntermediateDirectories:true)
        try Data().write(to:next.appendingPathComponent("Decks.log"))
        try Data((start+offer).utf8).write(to:next.appendingPathComponent("Power.log"))
        precondition(monitor.poll(receive) && names == ["A","B"])
        try fm.removeItem(at:next)
    }
    print("Deck selection across batches, midnight, startup and session changes passed")
}
