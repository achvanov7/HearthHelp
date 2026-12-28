import SwiftUI
import AppKit

enum Ink {
    static let paper = Color(red:0.090,green:0.103,blue:0.119)
    static let surface = Color(red:0.133,green:0.146,blue:0.170)
    static let text = Color(red:0.977,green:0.960,blue:0.923)
    static let quiet = Color(red:0.702,green:0.724,blue:0.752)
    static let line = text.opacity(0.09)
    static let brass = Color(red:0.970,green:0.781,blue:0.468)
    static let keep = Color(red:0.479,green:0.915,blue:0.729)
    static let swap = Color(red:1,green:0.584,blue:0.512)
}

struct Verdict {
    let name: String
    let call: String
    let impact: Double?
    let samples: Int?
    let position: String?
    var tint: Color {
        switch call {
        case "Keep": return Ink.keep
        case "Replace": return Ink.swap
        case "Flexible": return Ink.brass
        default: return Ink.quiet
        }
    }
    var symbol: String {
        switch call {
        case "Keep": return "checkmark.circle"
        case "Replace": return "arrow.triangle.2.circlepath"
        case "Flexible": return "equal.circle"
        default: return "minus.circle"
        }
    }
    var icon: some View {
        Image(systemName:symbol)
            .font(.system(size:14,weight:.medium))
            .frame(width:16,height:16)
            .accessibilityHidden(true)
    }
    init(name: String, call: String, impact: Double?, samples: Int?, position: String?) {
        self.name = name
        self.call = call
        self.impact = impact
        self.samples = samples
        self.position = position
    }
    init(id: String, advice: Advice) {
        let source = advice.source(id)
        let stat = source.row(id)
        let call = advice.call(id)
        self.init(name:Card(id).name,call:call,impact:call == "Low data" ? nil : stat?.mulliganImpact,
                  samples:stat?.mulliganCount,position:stat == nil ? nil : source.filters.position)
    }
    var score: String { impact.map { String(format:"%+.1f pp",$0) } ?? "" }

    static func preview(count:Int) -> [Verdict] {
        let position = count == 4 ? "On Coin" : "Going First"
        let cards = [
            Verdict(name:"Spire of Solitude",call:"Keep",impact:2.0,samples:1197,position:position),
            Verdict(name:"Deathwing, Worldbreaker",call:"Keep",impact:2.5,samples:442,position:"Both positions"),
            Verdict(name:"Caged Cranium",call:"Replace",impact:-2.5,samples:1040,position:position),
            Verdict(name:"Power Word: Shield",call:"Flexible",impact:0.8,samples:286,position:"Both positions")
        ]
        return Array(cards.prefix(count))
    }
}

/// Keep the lower edge by the card even if the text needs an extra line.
struct CardLabel: View {
    let value: Verdict
    var size = CGSize(width:190,height:72)

    private var scale: CGFloat { size.width / 190 }
    private var action: some View {
        Text(value.call)
            .font(.system(size:max(12,16*scale),weight:.semibold))
            .foregroundStyle(value.tint)
    }
    private var score: some View {
        Text(value.score).monospacedDigit()
            .font(.system(size:max(11,13*scale),weight:.medium))
            .foregroundStyle(Ink.quiet)
    }
    private func headline(icon: Bool) -> some View {
        HStack(spacing:icon ? 8 : 4) {
            if icon { value.icon.foregroundStyle(value.tint) }
            action
            if value.impact != nil {
                Spacer(minLength:0)
                score
            }
        }
    }
    private var evidence: some View {
        let count = value.samples?.formatted() ?? "—"
        let longCount = value.samples == nil ? "—" : count + (value.samples == 1 ? " sample" : " samples")
        let position = value.position == "Both positions" ? "Both" : value.position ?? "—"
        let tiny = position == "Going First" ? "First" : position
        return ViewThatFits(in:.horizontal) {
            HStack(spacing:8) {
                Text(position)
                Spacer(minLength:0)
                Text(longCount)
            }
            HStack(spacing:4) {
                Text(position)
                Spacer(minLength:0)
                Text("n=\(count)")
            }
            Text("\(tiny) · \(count)").fontWidth(.condensed)
            VStack(alignment:.leading,spacing:0) {
                Text(tiny)
                Text(count).fontWidth(.condensed)
            }
        }
        .font(.system(size:max(11,11*scale),weight:.regular))
        .monospacedDigit().foregroundStyle(Ink.quiet).lineLimit(1)
    }

    var body: some View {
        let compact = size.width < 168
        let inset: CGFloat = size.width < 76 ? 2 : size.width < 120 ? 4 : compact ? 8 : 12
        let shape = RoundedRectangle(cornerRadius:8)
        VStack(alignment:.leading,spacing:compact ? 2 : 4) {
            ViewThatFits(in:.horizontal) {
                if !compact { headline(icon:true) }
                headline(icon:false)
                VStack(alignment:.leading,spacing:0) {
                    action
                    if value.impact != nil { score }
                }
            }
            ViewThatFits(in:.horizontal) {
                Text(value.name)
                Text(value.name).fontWidth(.condensed)
            }
            .font(.system(size:max(11,12*scale),weight:.medium))
            .foregroundStyle(Ink.text).lineLimit(1)
            evidence
        }
        .padding(.leading,inset+4).padding(.trailing,inset)
        .padding(.vertical,compact ? 4 : 8)
        .frame(width:size.width,alignment:.leading)
        .frame(minHeight:size.height,alignment:.leading)
        .fixedSize(horizontal:false,vertical:true)
        .background(Ink.paper.opacity(0.97))
        .overlay(alignment:.leading) { Rectangle().fill(value.tint).frame(width:4) }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Ink.line))
        .shadow(color:.black.opacity(0.42),radius:4,y:2)
    }
}

struct LabelLayer: View {
    let labels: [Verdict]
    let message: String?
    let warning: Bool
    let placement: Placement
    var body: some View {
        GeometryReader { proxy in
            let slots = placement.slots(in:proxy.size,count:labels.count)
            ForEach(slots.indices,id:\.self) { i in
                let rect = slots[i]
                CardLabel(value:labels[i],size:rect.size)
                    .frame(width:rect.width,height:rect.height,alignment:.bottom)
                    .position(x:rect.midX,y:rect.midY)
            }
            if let message {
                // Leave room for the cards at the smallest window sizes.
                let bannerY = slots.first.map { $0.minY < 40 ? proxy.size.height * 0.9 : proxy.size.height * 0.06 }
                Text(message)
                    .font(.system(size:13,weight:.semibold))
                    .foregroundStyle(warning ? Ink.brass : Ink.text)
                    .padding(.horizontal,16).padding(.vertical,8)
                    .background(Ink.paper.opacity(0.97),in:RoundedRectangle(cornerRadius:5))
                    .position(x:proxy.size.width/2,y:bannerY ?? proxy.size.height * 0.06)
            }
        }.allowsHitTesting(false)
    }
}

struct HandHUD: View {
    @ObservedObject var model: Model
    private var live: Hand? { model.example ? nil : model.hand }
    var body: some View {
        if let hand = live {
            if let stats = model.stats {
                let all = stats.tables[0].opponentClass == "any"
                let message = [all ? "All opponents" : nil,
                               model.checkingMore ? "Checking remaining cards…" : nil].compactMap { $0 }.joined(separator:" · ")
                LabelLayer(labels:hand.ids.map { Verdict(id:$0,advice:stats) },
                           message:message.isEmpty ? nil : message,
                           warning:all,placement:model.placement)
            } else {
                let loading = "Checking HSGuru against \(className(hand.opponent))…"
                let error = model.verification ? "HSGuru needs verification · Open HearthHelp in the menu bar" :
                    model.failure.map { $0 + "  Open HearthHelp for details." }
                LabelLayer(labels:[],message:model.connecting ? "Connecting to HSGuru…" : error ?? loading,
                           warning:error != nil,placement:model.placement)
            }
        } else if model.previewCount > 0 {
            LabelLayer(labels:Verdict.preview(count:model.previewCount),message:"Layout preview · Sample cards",
                       warning:true,placement:model.placement)
        }
    }
}

@MainActor enum GameWindow {
    static func app() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier:"unity.Blizzard Entertainment.Hearthstone")
            .first { !$0.isTerminated }
    }

    static func resolution() -> CGSize? {
        let path = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/Blizzard/Hearthstone/options.txt")
        guard let options = try? String(contentsOf:path,encoding:.utf8) else { return nil }
        func number(_ key:String) -> Double? {
            options.split(whereSeparator:\.isNewline).first { $0.hasPrefix(key+"=") }
                .flatMap { Double($0.dropFirst(key.count+1)) }
        }
        guard let width = number("graphicswidth"), let height = number("graphicsheight") else { return nil }
        return CGSize(width:width,height:height)
    }

    static func frame(pid:pid_t, resolution:CGSize?) -> CGRect? {
        guard let desktopTop = NSScreen.screens.first?.frame.maxY,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],
                                                     kCGNullWindowID) as? [[String:Any]] else { return nil }
        let windows = info.compactMap { row -> CGRect? in
            guard row[kCGWindowOwnerPID as String] as? pid_t == pid,
                  row[kCGWindowLayer as String] as? Int == 0,
                  let bounds = row[kCGWindowBounds as String] as? [String:Any],
                  let rect = CGRect(dictionaryRepresentation:bounds as CFDictionary),
                  rect.width >= 480, rect.height >= 320 else { return nil }
            return rect
        }
        guard let rect = windows.max(by:{ $0.width*$0.height < $1.width*$1.height }) else { return nil }
        let full = NSScreen.screens.contains { screen in
            abs(screen.frame.minX-rect.minX) < 2 && abs(desktopTop-screen.frame.maxY-rect.minY) < 2 &&
            abs(screen.frame.width-rect.width) < 2 && abs(screen.frame.height-rect.height) < 2
        }
        return Placement.playfield(quartz:rect,desktopTop:desktopTop,fullScreen:full,resolution:resolution)
    }
}

final class GlassPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor final class Overlay {
    let glass = GlassPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],
                           backing:.buffered,defer:false)
    private var resolution: CGSize?
    init(model: Model) {
        glass.backgroundColor = .clear
        glass.isOpaque = false
        glass.isReleasedWhenClosed = false
        glass.hasShadow = false
        glass.ignoresMouseEvents = true
        glass.isMovable = false
        glass.level = .floating
        glass.hidesOnDeactivate = false
        glass.animationBehavior = .none
        glass.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.transient]
        let host = NSHostingView(rootView:HandHUD(model:model))
        host.sizingOptions = []
        glass.contentView = host
    }
    func hide() {
        if glass.isVisible { glass.orderOut(nil) }
        resolution = nil
    }
    enum State { case inactive, missing, visible }
    @discardableResult func follow(preview:Bool = false) -> State {
        guard let game = GameWindow.app(), !game.isHidden else { hide(); return .inactive }
        guard game.isActive || (preview && NSApp.isActive) else { hide(); return .inactive }
        if resolution == nil { resolution = GameWindow.resolution() }
        guard let rect = GameWindow.frame(pid:game.processIdentifier,resolution:resolution) else {
            hide()
            return .missing
        }
        if glass.frame != rect { glass.setFrame(rect,display:true) }
        if !glass.isVisible { glass.orderFrontRegardless() }
        return .visible
    }
}
