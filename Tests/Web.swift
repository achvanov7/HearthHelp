import AppKit
import WebKit

// Render a local fixture. No visits, cookies or messages to HSGuru.
@main @MainActor final class Web: NSObject, WKScriptMessageHandler {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(Web(),name:"result")
        let web = WKWebView(frame:NSMakeRect(0,0,1000,680),configuration:config)
        let extensionJS = try ["rows.js","hand.js"].map {
            try String(contentsOfFile:"Extension/" + $0,encoding:.utf8)
        }.joined(separator:"\n")
        let html = """
        <!doctype html><title>Quest Priest Deck Card Stats (Standard)</title><body>2 hours ago<br>Games: 4567<br>Past Week<br>Standard<br>Top 1k<br>VS Mage<br>Coin?<br>
        <div hidden><a data-phx-link="patch" href="?rank=all&period=past_week">All</a>
        <a data-phx-link="patch" aria-selected href="?rank=top_legend&period=past_week">Top 1k</a></div>
        <div hidden><a data-phx-link="patch" href="?rank=top_legend&period=patch_37.2.2">37.2.2</a>
        <a data-phx-link="patch" aria-selected href="?rank=top_legend&period=past_week">Past Week</a></div><div id="card-stats-table-main-table"><table>
        <thead><tr><th>Card</th><th><a phx-value-sort_by="mull_impact">Impact</a></th>
        <th><a phx-value-sort_by="mull_count">Count</a></th></tr></thead>
        <tbody><tr><td><a href="/card/1" aria-label="↑x Soothsayer">Soothsayer</a></td>
        <td>+6.6%</td><td>1667</td></tr></tbody></table>
        </div><script>
        const readPage = () => JSON.parse(\(try String(contentsOfFile:".build/read-table.js",encoding:.utf8)));
        const deferred = readPage().state === "waiting";
        document.addEventListener("DOMContentLoaded", () => {
        const directPage = readPage();
        const selected = document.querySelector("a[aria-selected]");
        selected.removeAttribute("aria-selected");
        selected.previousElementSibling.setAttribute("aria-selected","");
        const mismatch = readPage().state === "invalid";
        selected.previousElementSibling.removeAttribute("aria-selected");
        selected.setAttribute("aria-selected","");
        const directOK = deferred && mismatch && directPage.menu?.ranks[1].label === "Top 1k" &&
            directPage.menu?.periods[0].value === "patch_37.2.2" && directPage.rows[0].cardName === "Soothsayer" &&
            directPage.rows[0].mulliganImpact === 6.6 && directPage.rows[0].mulliganCount === 1667 &&
            directPage.games === 4567 && directPage.updated === "2 hours ago";

        webkit.messageHandlers.result.postMessage(String(location.href));
        \(extensionJS)
        const rootForTest = document.querySelector("aside");
        const rowForTest = document.querySelector("tbody tr");
        const ok = directOK && !!rootForTest && !!rowForTest.style.outline;
        webkit.messageHandlers.result.postMessage(String(ok));
        const fresh = rowForTest.cloneNode(true);
        fresh.style.outline = "";
        rowForTest.replaceWith(fresh);
        setTimeout(() => webkit.messageHandlers.result.postMessage(
            ok && !!fresh.style.outline && document.querySelectorAll("aside").length === 1
        ), 500);
        });
        </script>
        """
        let url = URL(string:"https://example.invalid/card-stats?format=2&rank=top_legend&period=past_week&deck_id=1&show_counts=yes&opponent_class=MAGE#hh=Soothsayer%7CB%7CC")!
        web.loadHTMLString(html,baseURL:url)
        Timer.scheduledTimer(withTimeInterval:7,repeats:false) { _ in exit(2) }
        withExtendedLifetime(web) { app.run() }
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let message = message.body as? String { print(message); return }
        let passed = message.body as? Bool == true
        print("Rendered hand and updated table:",passed)
        exit(passed ? 0 : 1)
    }
}
