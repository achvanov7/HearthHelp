import Foundation

@MainActor protocol LookupReader: AnyObject {
    func stop()
    func connect() async throws
    func identify(_ deck: Deck) async throws -> Identity
    func resolve(_ selection: FilterSelection, hand: Hand) async throws -> GuruFilters
    func subject(_ identity: Identity, filters: GuruFilters) async throws -> Subject
    func table(_ subject: Subject, opponent: String, exact: Bool) async throws -> Stats
}

/// One offer keeps its filters even when verification interrupts the lookup.
struct Offer {
    let hand: Hand
    let selection: FilterSelection
    let anyClass: Bool
    var example = false
}

struct LookupState {
    enum Phase { case idle, connecting, loading, complete, failed(Error) }
    var offer: Offer?
    var subject: Subject?
    var advice: Advice?
    var phase: Phase = .idle
    enum Access { case unchecked, connected, verificationRequired }
    var access: Access = .unchecked
    var connected: Bool { access == .connected }
    var verification: Bool { access == .verificationRequired }

    var connecting: Bool {
        if case .connecting = phase { return true }
        return false
    }
    var checkingMore: Bool {
        if case .loading = phase { return advice != nil }
        return false
    }
    var failure: String? {
        if case .failed(let error) = phase { return error.localizedDescription }
        return nil
    }
}

/// Owns the only operation allowed to publish results for the current hand.
@MainActor final class Lookup {
    private let reader: LookupReader
    private var task: Task<Void,Never>?
    private(set) var state: LookupState {
        didSet { onChange?(state) }
    }
    var onChange: ((LookupState) -> Void)?

    init(reader: LookupReader, state: LookupState = LookupState()) {
        self.reader = reader
        self.state = state
    }

    private func cancel() {
        task?.cancel()
        task = nil
        reader.stop()
    }

    func clear() {
        cancel()
        state = LookupState(access:state.access)
    }

    func load(_ offer: Offer) {
        cancel()
        state = LookupState(offer:offer, phase:.loading, access:state.connected ? .connected : .unchecked)
        start(connect:false)
    }

    func connect() {
        cancel()
        state.phase = .connecting
        start(connect:true)
    }

    func retry() {
        guard state.offer != nil else { return }
        cancel()
        state.phase = .loading
        start(connect:false)
    }

    func waitForCompletion() async { await task?.value }

    private func start(connect: Bool) {
        task = Task {
            do {
                try Task.checkCancellation()
                if connect {
                    try await reader.connect()
                    try Task.checkCancellation()
                    state.access = .connected
                }
                if let offer = state.offer {
                    if connect { state.phase = .loading }
                    try await read(offer)
                    try Task.checkCancellation()
                }
                state.access = .connected
                state.phase = .complete
            } catch {
                guard !Task.isCancelled else { return }
                if case GuruError.verify = error { state.access = .verificationRequired }
                else { state.access = .unchecked }
                state.phase = .failed(error)
            }
        }
    }

    private func read(_ offer: Offer) async throws {
        let hand = offer.hand
        let identity = try await reader.identify(hand.deck)
        try Task.checkCancellation()
        let filters = try await reader.resolve(offer.selection,hand:hand)
        try Task.checkCancellation()
        if state.advice == nil { state.subject = Subject(identity:identity,deckID:nil,filters:filters) }
        let subject = try await reader.subject(identity,filters:filters)
        try Task.checkCancellation()
        if state.advice == nil { state.subject = subject }
        func publish(_ advice: Advice) {
            guard !Task.isCancelled else { return }
            var next = state
            next.subject = subject
            next.advice = advice
            state = next
        }
        let result = try await Advice.lookup(hand,subject:subject,anyClass:offer.anyClass,
                                             progress:publish,fetch:reader.table)
        try Task.checkCancellation()
        publish(result)
    }
}
