import SwiftUI
import AppKit

@main @MainActor final class App: NSObject, NSApplicationDelegate {
    private let model = Model()
    private let monitor = Monitor()
    private lazy var overlay = Overlay(model:model)
    private var previewEnd = Date.distantPast
    private var fallback = false
    private var dismissed = false
    private var status: NSStatusItem!
    private var window: NSPanel!
    private var timeout: Timer?
    private var timer: Timer?
    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        let hand = NSImage(named:"HearthHandTemplate")
        hand?.isTemplate = true
        status.button?.image = hand
        status.button?.setAccessibilityLabel("HearthHelp")
        status.button?.toolTip = "HearthHelp"
        let menu = NSMenu()
        menu.addItem(withTitle:"Show HearthHelp",action:#selector(showPanel),keyEquivalent:"").target = self
        menu.addItem(withTitle:"Hide panel",action:#selector(hidePanel),keyEquivalent:"").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit HearthHelp",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        status.menu = menu

        let host = NSHostingView(rootView:Panel(model:model))
        window = NSPanel(contentRect:NSRect(x:0,y:0,width:368,height:300),
                         styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isMovable = true
        window.isMovableByWindowBackground = false
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        window.contentView = host
        window.setContentSize(host.fittingSize)
        if !window.setFrameUsingName("HearthHelpPosition"), let screen = NSScreen.main?.visibleFrame {
            window.setFrameTopLeftPoint(.init(x:screen.maxX - 396,y:screen.maxY - 48))
        }
        window.setFrameAutosaveName("HearthHelpPosition")
        model.preview = { [weak self] count in
            guard let self, self.model.hand == nil else { return }
            self.previewEnd = Date().addingTimeInterval(15)
            self.model.previewCount = count
            self.present()
        }
        model.hide = { [weak self] in self?.hidePanel() }
        tick()
        if !CommandLine.arguments.contains("--background") { showPanel() }
        timer = Timer.scheduledTimer(withTimeInterval:0.2,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        if CommandLine.arguments.contains("--connect") { model.connect() }
        if CommandLine.arguments.contains("--example") { model.load(.example,preview:true) }
    }

    @objc func showPanel() {
        dismissed = false
        fallback = false
        window.orderFrontRegardless()
    }
    @objc func hidePanel() {
        if model.example { model.clear() }
        if model.hand != nil { dismissed = true }
        fallback = false
        window.orderOut(nil)
    }
    private func finish() {
        timeout?.invalidate()
        overlay.hide()
        if model.previewCount > 0 { model.previewCount = 0 }
        if model.hand != nil { model.clear(); hidePanel() }
    }
    private func present() {
        if model.previewCount > 0 {
            if Date() >= previewEnd {
                model.previewCount = 0
                overlay.hide()
            } else { overlay.follow(preview:true) }
            return
        }
        guard model.hand != nil, !model.example, model.aboveCards else {
            overlay.hide()
            return
        }
        // Only fall back when the game is active and its frame is unavailable.
        // Switching to another app should never bring up the side panel.
        if overlay.follow() == .missing {
            if !window.isVisible && !dismissed {
                fallback = true
                window.orderFrontRegardless()
            }
        } else if fallback {
            window.orderOut(nil)
            fallback = false
        }
    }
    private func tick() {
        let found = monitor.poll { event in
            switch event {
            case .clear: finish()
            case .offer(let hand):
                model.load(hand)
                dismissed = false
                fallback = false
                if model.aboveCards { window.orderOut(nil) } else { showPanel() }
                timeout?.invalidate()
                timeout = Timer.scheduledTimer(withTimeInterval:65,repeats:false) { [weak self] _ in
                    MainActor.assumeIsolated { self?.finish() }
                }
            }
        }
        if model.logsFound != found { model.logsFound = found }
        present()
    }
}
