import Cocoa
import WebKit

/// A single first-party WebKit session. Only the connection window is shown.
/// The game never receives input and no site cookies leave WebKit.
@MainActor final class Direct: NSObject, WKNavigationDelegate {
    private let window = NSWindow(contentRect:NSMakeRect(0,0,940,600),
                                  styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
    private let web = WKWebView(frame:NSMakeRect(0,0,940,600))
    private var catalog = [URL:(Date,[GuruPage.Entry])]()
    var onMenu: ((GuruMenu) -> Void)?
    private var recentMenu: (date:Date, menu:GuruMenu)?
    private var requestID = UUID()
    private let script: String
    private var failed = false
    private(set) var needsVerification = false

    override init() {
        script = (try? String(contentsOf:Bundle.main.url(forResource:"read-table",withExtension:"js")
            ?? URL(fileURLWithPath:"Resources/read-table.js"),encoding:.utf8)) ?? ""
        super.init()
        window.title = "HearthHelp · www.hsguru.com"
        window.isReleasedWhenClosed = false
        window.contentView = web
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        web.navigationDelegate = self
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url
        let allowed = action.targetFrame?.isMainFrame == false ||
            (url?.scheme == "https" && url?.host == "www.hsguru.com")
        #if TESTING
        if !allowed { print("Blocked navigation", url?.host as Any) }
        #endif
        decisionHandler(allowed ? .allow : .cancel)
    }
    func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { failed = true }
    }

    func stop() {
        requestID = UUID()
        web.stopLoading()
        window.orderOut(nil)
    }

    func connect(example: Subject? = nil, opponent: String = "MAGE") async throws {
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        _ = try await checkAccess(example:example,opponent:opponent,interactive:true)
    }

    private func checkAccess(example:Subject? = nil, opponent:String = "MAGE", interactive:Bool) async throws -> GuruMenu? {
        let name = "Quest Priest"
        let demo = example ?? Subject(identity:Identity(name:name,deckcode:"",archetype:name),deckID:nil)
        let result = try await read(demo.table(opponent:opponent,exact:demo.deckID != nil),state:"table",interactive:interactive)
        _ = try result.validated(subject:demo,opponent:opponent,exact:demo.deckID != nil)
        return result.menu
    }

    func resolve(_ selection: FilterSelection, hand: Hand) async throws -> GuruFilters {
        var menu = GuruMenu.initial
        if selection.period == .latest {
            if let cached = recentMenu, -cached.date.timeIntervalSinceNow < 900 {
                menu = cached.menu
            } else {
                guard let live = try await checkAccess(interactive:false) else { throw GuruError.noPatch }
                menu = live
            }
        }
        return try selection.resolve(menu:menu,hand:hand)
    }

    private func read(_ url: URL, state: String, interactive: Bool = false) async throws -> GuruPage {
        try Task.checkCancellation()
        guard !script.isEmpty else { throw GuruError.invalid }
        let token = UUID()
        requestID = token
        failed = false
        web.load(URLRequest(url:url))
        let start = Date()
        var sawChallenge = false
        #if TESTING
        var logState = ""
        #endif
        while -start.timeIntervalSinceNow < (interactive ? 120 : 8) {
            try await Task.sleep(nanoseconds: 200_000_000)
            guard requestID == token else { throw CancellationError() }
            if interactive && !window.isVisible { throw GuruError.verify }
            if failed { throw GuruError.timeout }
            #if TESTING
            let status = "\(web.url?.path ?? "-") \(web.title ?? "-")"
            if logState != status { print("Page",status);logState=status }
            #endif
            // Wait for the real table. Verification stays entirely in WebKit.
            if web.title?.lowercased().contains("just a moment") == true {
                sawChallenge = true
                if !interactive && -start.timeIntervalSinceNow > 2.5 {
                    needsVerification = true
                    throw GuruError.verify
                }
                continue
            }
            guard web.url?.host == "www.hsguru.com",
                  let raw = try? await web.evaluateJavaScript(script, in:nil, contentWorld:.defaultClient) as? String,
                  let page = try? JSONDecoder().decode(GuruPage.self,from:Data(raw.utf8)) else { continue }
            try Task.checkCancellation()
            guard requestID == token else { throw CancellationError() }
            if page.state == "verify" {
                sawChallenge = true
                if !interactive && -start.timeIntervalSinceNow > 2.5 {
                    needsVerification = true
                    throw GuruError.verify
                }
                continue
            }
            #if TESTING
            if page.state != "waiting" { print(page.state, page.url == url,page.games as Any,page.updated as Any) }
            #endif
            guard page.url == url else { continue }
            if page.state == "restricted" { throw GuruError.restricted }
            if page.state == "invalid" { throw GuruError.invalid }
            if page.state == state {
                needsVerification = false
                if let menu = page.menu {
                    recentMenu = (Date(),menu)
                    onMenu?(menu)
                }
                return page
            }
        }
        needsVerification = sawChallenge
        throw sawChallenge ? GuruError.verify : GuruError.timeout
    }

    func listings(_ name: String, filters: GuruFilters = .standard) async throws -> [GuruPage.Entry] {
        let url = filters.listing(name)
        if let (date,entries) = catalog[url], -date.timeIntervalSinceNow < 3600 { return entries }
        let entries = try await read(url,state:"listing").decks ?? []
        if !entries.isEmpty { catalog[url] = (Date(),entries) }
        return entries
    }

    func subject(_ identity: Identity, filters: GuruFilters = .standard) async throws -> Subject {
        guard let name = identity.archetype else { throw GuruError.unknown }
        do {
            let entries = try await listings(name,filters:filters)
            return Subject(identity:identity,deckID:entries.first { $0.code == identity.deckcode }?.id,filters:filters)
        } catch GuruError.timeout {
            // A missing listing must not prevent the archetype query.
            return Subject(identity:identity,deckID:nil,filters:filters)
        }
    }

    func table(_ subject: Subject, opponent: String, exact: Bool) async throws -> Stats {
        let page = try await read(subject.table(opponent:opponent,exact:exact),state:"table")
        return try page.validated(subject:subject,opponent:opponent,exact:exact)
    }

    func advice(_ hand: Hand, subject: Subject, anyClass: Bool,
                progress: (Advice) -> Void = { _ in }) async throws -> Advice {
        try await Advice.lookup(hand,subject:subject,anyClass:anyClass,progress:progress) { query, opponent, exact in
            try await self.table(query,opponent:opponent,exact:exact)
        }
    }
}
