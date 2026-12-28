import Foundation

@MainActor private final class ScriptedReader: LookupReader {
    var failure: GuruError? = .verify
    var duringFallback: (() -> Void)?
    var duringConnect: (() -> Void)?
    func stop() {}
    func connect() async throws { duringConnect?() }
    func identify(_ deck: Deck) async throws -> Identity {
        Identity(name:"Test",deckcode:deck.code,archetype:"Priest")
    }
    func resolve(_ selection: FilterSelection, hand: Hand) async throws -> GuruFilters {
        try selection.resolve(menu:.initial,hand:hand)
    }
    func subject(_ identity: Identity, filters: GuruFilters) async throws -> Subject {
        Subject(identity:identity,deckID:42,filters:filters)
    }
    func table(_ subject: Subject, opponent: String, exact: Bool) async throws -> Stats {
        if !exact {
            duringFallback?()
            if let failure { throw failure }
        }
        let rows = (exact ? ["A"] : ["B","C"]).map {
            Stat(cardId:$0,dbfId:nil,cardName:nil,mulliganImpact:2,mulliganCount:200)
        }
        return Stats(deckId:exact ? 42 : nil,games:500,updated:nil,opponentClass:opponent,
                     rows:rows,filters:subject.filters)
    }
}

@MainActor func checkLookup() async {
    let reader = ScriptedReader()
    let lookup = Lookup(reader:reader)
    let hand = Hand(deck:.example,opponent:"MAGE",ids:["A","B","C"])
    let offer = Offer(hand:hand,selection:FilterSelection(position:.matched),anyClass:false)
    reader.duringFallback = {
        precondition(lookup.state.checkingMore && lookup.state.advice?.rated == 1)
    }
    lookup.load(offer)
    await lookup.waitForCompletion()
    precondition(lookup.state.verification && !lookup.state.connected && !lookup.state.checkingMore)
    precondition(lookup.state.advice?.rated == 1 && lookup.state.failure != nil)
    reader.failure = nil
    lookup.connect()
    precondition(lookup.state.connecting && lookup.state.advice?.rated == 1)
    await lookup.waitForCompletion()
    precondition(lookup.state.connected && !lookup.state.verification && lookup.state.failure == nil)
    precondition(lookup.state.advice?.rated == 3)

    for reason in [GuruError.timeout, .restricted] {
        reader.failure = reason
        lookup.load(offer)
        await lookup.waitForCompletion()
        precondition(lookup.state.failure == reason.localizedDescription && !lookup.state.verification)
        precondition(lookup.state.advice?.rated == 1)
    }
    reader.failure = nil
    reader.duringFallback = { lookup.clear() }
    lookup.retry()
    await lookup.waitForCompletion()
    precondition(lookup.state.offer == nil && lookup.state.advice == nil && lookup.state.failure == nil)
    reader.duringFallback = nil
    reader.failure = .verify
    lookup.load(offer)
    await lookup.waitForCompletion()
    reader.duringConnect = { lookup.clear() }
    lookup.connect()
    await lookup.waitForCompletion()
    precondition(lookup.state.offer == nil && lookup.state.advice == nil && !lookup.state.connected)
    reader.duringConnect = nil
    print("Partial lookup, verification, reconnect, retry and cancellation passed")
}
