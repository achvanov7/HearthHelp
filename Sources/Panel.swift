import SwiftUI
import AppKit

@MainActor final class Model: ObservableObject {
    @Published var hand: Hand?
    @Published var subject: Subject?
    @Published var stats: Advice?
    @Published var checkingMore = false
    @Published var failure: String?
    @Published var example = false
    @Published var logsFound = true
    @Published var anyClass = UserDefaults.standard.bool(forKey:"includeAll") {
        didSet { UserDefaults.standard.set(anyClass, forKey:"includeAll") }
    }
    @Published var connecting = false
    @Published var connected = false
    @Published var verification = false
    @Published var selection: FilterSelection {
        didSet { defaults.set(try? JSONEncoder().encode(selection),forKey:"guruSelection") }
    }
    @Published private(set) var menu: GuruMenu
    private let defaults: UserDefaults
    @Published var aboveCards = !UserDefaults.standard.bool(forKey:"useSidePanel") {
        didSet { UserDefaults.standard.set(!aboveCards,forKey:"useSidePanel") }
    }
    @Published var placement = Placement(
        heightOffset: UserDefaults.standard.double(forKey:"heightOffset"),
        spread: UserDefaults.standard.double(forKey:"spread").nonzeroDefault,
        labelScale: UserDefaults.standard.double(forKey:"labelScale").nonzeroDefault
    ) {
        didSet {
            UserDefaults.standard.set(placement.heightOffset,forKey:"heightOffset")
            UserDefaults.standard.set(placement.spread,forKey:"spread")
            UserDefaults.standard.set(placement.labelScale,forKey:"labelScale")
        }
    }
    @Published var expanded = false
    @Published var previewHand = 3
    @Published var previewCount = 0
    var preview: (Int) -> Void = { _ in }
    private lazy var browser: Direct = {
        let reader = Direct()
        reader.onMenu = { [weak self] menu in
            guard let self, self.menu != menu else { return }
            self.menu = menu
            self.defaults.set(try? JSONEncoder().encode(menu),forKey:"guruMenu")
        }
        return reader
    }()
    private let api = Guru()
    private var task: Task<Void,Never>?
    var hide: () -> Void = {}

    init(defaults:UserDefaults = .standard) {
        self.defaults = defaults
        selection = defaults.data(forKey:"guruSelection").flatMap {
            try? JSONDecoder().decode(FilterSelection.self,from:$0)
        } ?? FilterSelection()
        menu = defaults.data(forKey:"guruMenu").flatMap {
            try? JSONDecoder().decode(GuruMenu.self,from:$0)
        } ?? .initial
    }

    func clear() {
        previewCount = 0
        task?.cancel()
        browser.stop()
        connecting = false
        subject = nil
        stats = nil
        checkingMore = false
        hand = nil
        failure = nil
        example = false
    }
    func connect() {
        let pending = hand, preview = example
        task?.cancel()
        connecting = true
        failure = nil
        task = Task {
            do {
                try await browser.connect()
                try Task.checkCancellation()
                connected = true
                verification = false
                connecting = false
                if let pending { load(pending,preview:preview) }
            } catch {
                if !Task.isCancelled {
                    connected = false
                    connecting = false
                    failure = error.localizedDescription
                }
            }
        }
    }
    func load(_ offer: Hand, preview: Bool = false) {
        clear()
        verification = false
        hand = offer
        example = preview
        let selected = selection
        task = Task {
            do {
                let identity = try await api.identify(offer.deck)
                try Task.checkCancellation()
                let filters = try await browser.resolve(selected,hand:offer)
                try Task.checkCancellation()
                subject = Subject(identity:identity,deckID:nil,filters:filters)
                let found = try await browser.subject(identity,filters:filters)
                try Task.checkCancellation()
                subject = found
                let result = try await browser.advice(offer,subject:found,anyClass:anyClass) { partial in
                    self.checkingMore = true
                    self.stats = partial
                }
                try Task.checkCancellation()
                checkingMore = false
                stats = result
                connected = true
                verification = false
            } catch {
                if !Task.isCancelled {
                    checkingMore = false
                    verification = browser.needsVerification
                    if verification { connected = false }
                    failure = error.localizedDescription
                }
            }
        }
    }
}

private extension Double {
    var nonzeroDefault: Double { self == 0 ? 1 : self }
}

// Track drags even when the nonactivating panel isn't the key window.
struct PanelDragHandle: NSViewRepresentable {
    final class DragView: NSView {
        private var grabPoint: NSPoint?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func resetCursorRects() {
            super.resetCursorRects()
            addCursorRect(bounds,cursor:.openHand)
        }
        override func mouseDown(with event: NSEvent) {
            grabPoint = event.locationInWindow
        }
        override func mouseDragged(with event: NSEvent) {
            guard let window, let grabPoint else { return }
            let pointer = window.convertPoint(toScreen:event.locationInWindow)
            var origin = NSPoint(x:pointer.x - grabPoint.x,y:pointer.y - grabPoint.y)
            if let screen = NSScreen.screens.first(where:{ $0.frame.contains(pointer) }) {
                let visible = screen.visibleFrame
                origin.y = min(origin.y, visible.maxY - window.frame.height)
                origin.y = max(origin.y, visible.minY + 64 - window.frame.height)
            }
            window.setFrameOrigin(origin)
        }
        override func mouseUp(with event: NSEvent) {
            grabPoint = nil
            if let window, !window.frameAutosaveName.isEmpty {
                window.saveFrame(usingName:window.frameAutosaveName)
            }
        }
    }
    func makeNSView(context: Context) -> DragView {
        let handle = DragView()
        handle.toolTip = "Drag to move HearthHelp"
        return handle
    }
    func updateNSView(_ nsView: DragView, context: Context) {}
}

private struct Wordmark: View {
    var body: some View {
        HStack(spacing:12) {
            if let mark = NSImage(named:"HearthHand") {
                Image(nsImage:mark).frame(width:44,height:44).accessibilityHidden(true)
            }
            VStack(alignment:.leading,spacing:2) {
                Text("HearthHelp").font(.system(size:21,weight:.semibold,design:.serif))
                Text("Ranked Standard").font(.system(size:12)).foregroundStyle(Ink.quiet)
            }
        }
    }
}

private struct ControlButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:12,weight:.semibold))
            .foregroundStyle(primary ? Ink.paper : Ink.text)
            .padding(.horizontal,12).frame(height:32)
            .background(primary ? Ink.brass : Ink.surface,in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Ink.line))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct Panel: View {
    @ObservedObject var model: Model
    private var rule: some View { Rectangle().fill(Ink.line).frame(height:1) }
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:8) {
                HStack(spacing:12) {
                    Wordmark()
                    Spacer()
                    if model.example { Text("Example").font(.system(size:12,weight:.medium)).foregroundStyle(Ink.quiet) }
                    VStack(spacing:3) {
                        ForEach(0..<3,id:\.self) { _ in
                            HStack(spacing:3) {
                                Circle().frame(width:2,height:2)
                                Circle().frame(width:2,height:2)
                            }
                        }
                    }.foregroundStyle(Ink.quiet).accessibilityHidden(true)
                }
                .padding([.top,.leading],20).padding(.bottom,16)
                .overlay { PanelDragHandle() }
                Button { model.hide() } label: {
                    Image(systemName:"xmark").font(.system(size:12,weight:.medium))
                        .frame(width:24,height:24).contentShape(Rectangle()).foregroundStyle(Ink.quiet)
                }.help("Hide panel and keep watching").padding(.trailing,20).padding(.top,4)
            }
            VStack(alignment:.leading,spacing:0) {
                rule
                if let hand = model.hand { details(hand) } else { settings }
            }.padding([.horizontal,.bottom],20)
        }
        .frame(width:372,alignment:.leading)
        .background(Ink.paper)
        .clipShape(RoundedRectangle(cornerRadius:16))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Ink.line).allowsHitTesting(false))
        .buttonStyle(.plain).foregroundStyle(Ink.text).tint(Ink.brass)
        .font(.system(size:13)).preferredColorScheme(.dark)
    }

    private func status(_ title:String, _ text:String, ok:Bool) -> some View {
        HStack(spacing:8) {
            Circle().fill(ok ? Ink.keep : Ink.brass).frame(width:6,height:6)
            Text(title).fontWeight(.medium).frame(width:84,alignment:.leading)
            Text(text).foregroundStyle(Ink.quiet).font(.system(size:12))
            Spacer(minLength:0)
        }.frame(minHeight:32)
    }

    private var guruStatus: String {
        if model.connecting { return "Checking…" }
        if model.connected { return "Connected" }
        if model.verification { return "Verify access" }
        return model.failure == nil ? "Not checked" : "Check failed"
    }

    @ViewBuilder var settings: some View {
        VStack(alignment:.leading,spacing:4) {
            status("Hearthstone",model.logsFound ? "Watching game logs" : "Waiting for logs",ok:model.logsFound)
            HStack(spacing:8) {
                status("HSGuru",guruStatus,ok:model.connected && !model.connecting)
                connectButton
            }
            if let failure = model.failure { notice(failure) }
            if !model.logsFound { notice("Enable Decks and Power logging in Hearthstone") }
        }.padding(.vertical,12)
        rule
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:12) {
                filterMenu("Rank",selection:$model.selection.rank,options:model.menu.ranks)
                filterMenu("Period",selection:$model.selection.period,options:[.latest] + model.menu.periods)
            }
            if !model.menu.ranks.contains(model.selection.rank) ||
                (model.selection.period != .latest && !model.menu.periods.contains(model.selection.period)) {
                notice("Saved filter unavailable. Reconnect or choose another filter.")
            } else if model.selection.period == .latest, let current = model.menu.latestPatch {
                Text("Latest numbered patch · " + current.label).foregroundStyle(Ink.quiet)
            }
            sampleControls
            Toggle("Use all opponents if class data is missing",isOn:$model.anyClass)
        }.toggleStyle(.checkbox).font(.system(size:12)).padding(.vertical,16)
        rule
        VStack(alignment:.leading,spacing:12) {
            Text("Mulligan display").font(.system(size:12,weight:.medium)).foregroundStyle(Ink.quiet)
            segments {
                segment("Above cards",symbol:"rectangle.split.3x1",selected:model.aboveCards) {
                    model.aboveCards = true
                    model.preview(0)
                }
                segment("Side panel",symbol:"sidebar.right",selected:!model.aboveCards) {
                    model.aboveCards = false
                    model.preview(0)
                }
            }
            if model.aboveCards {
                Button {
                    model.expanded.toggle()
                    if !model.expanded { model.preview(0) }
                } label: {
                    HStack {
                        Image(systemName:"slider.horizontal.3")
                        Text("Adjust card labels")
                        Spacer()
                        Image(systemName:model.expanded ? "chevron.up" : "chevron.down").font(.caption)
                    }.contentShape(Rectangle())
                }.foregroundStyle(Ink.text)
                if model.expanded { adjustments }
            }
        }.padding(.vertical,16)
        rule
        HStack(spacing:8) {
            Button("Try an example") { model.load(.example,preview:true) }
                .foregroundStyle(Ink.quiet).disabled(model.connecting)
            Spacer()
            Button("Hide until game") { model.hide() }.buttonStyle(ControlButton(primary:model.connected))
        }.padding(.top,16)
    }

    private var sampleControls: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(alignment:.top,spacing:12) {
                choice("Starting position",value:model.selection.position.rawValue) {
                    ForEach(FilterSelection.Position.allCases,id:\.self) { position in
                        Button { model.selection.position = position } label: {
                            if position == model.selection.position { Label(position.rawValue,systemImage:"checkmark") }
                            else { Text(position.rawValue) }
                        }
                    }
                }
                HStack(alignment:.bottom,spacing:8) {
                    choice("Min. samples",value:String(model.selection.minimum)) {
                        ForEach([1,10,25,50,75,100,150,200,300,500,1000],id:\.self) { n in
                            Button { model.selection.minimum = n } label: {
                                if n == model.selection.minimum { Label(String(n),systemImage:"checkmark") }
                                else { Text(String(n)) }
                            }
                        }
                    }
                    HStack(spacing:0) {
                        adjustMinimum(-1)
                        Rectangle().fill(Ink.line).frame(width:1,height:16)
                        adjustMinimum(1)
                    }
                    .background(Ink.surface,in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Ink.line).allowsHitTesting(false))
                }.frame(maxWidth:.infinity)
            }
            if model.selection.position == .automatic {
                Text("Use both positions when a card falls below the minimum.")
                    .foregroundStyle(Ink.quiet).fixedSize(horizontal:false,vertical:true)
            }
        }
    }

    private func adjustMinimum(_ delta:Int) -> some View {
        let title = delta > 0 ? "Increase minimum by one" : "Decrease minimum by one"
        let enabled = FilterSelection.range.contains(model.selection.minimum + delta)
        return Button { model.selection.minimum += delta } label: {
            Image(systemName:delta > 0 ? "plus" : "minus")
                .font(.system(size:12,weight:.medium))
                .foregroundStyle(enabled ? Ink.text : Ink.quiet)
                .frame(width:28,height:32).contentShape(Rectangle())
        }.accessibilityLabel(title).help(title).disabled(!enabled)
    }

    private func filterMenu(_ title:String, selection:Binding<GuruOption>, options:[GuruOption]) -> some View {
        choice(title,value:selection.wrappedValue.title) {
            ForEach(options,id:\.value) { item in
                Button { selection.wrappedValue = item } label: {
                    if selection.wrappedValue == item { Label(item.title,systemImage:"checkmark") }
                    else { Text(item.title) }
                }
            }
        }
    }

    private func choice<Items:View>(_ title:String, value:String, @ViewBuilder items:() -> Items) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text(title).fontWeight(.medium).foregroundStyle(Ink.quiet)
            Menu(content:items) { Text(value).lineLimit(1) }
                .menuStyle(.borderlessButton).tint(Ink.text)
                .padding(.horizontal,8).frame(maxWidth:.infinity,minHeight:32,alignment:.leading)
                .background(Ink.surface,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Ink.line).allowsHitTesting(false))
                .accessibilityLabel(title).accessibilityValue(value).help(value)
        }.frame(maxWidth:.infinity)
    }

    private func segments<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing:4,content:content).padding(4)
            .background(.black.opacity(0.28),in:RoundedRectangle(cornerRadius:12))
    }

    private func segment(_ title:String,symbol:String? = nil,selected:Bool,action:@escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:8) {
                if let symbol { Image(systemName:symbol).frame(width:16) }
                Text(title)
            }.font(.system(size:12,weight:.semibold))
                .foregroundStyle(selected ? Ink.text : Ink.quiet)
                .frame(maxWidth:.infinity,minHeight:32)
                .background(selected ? Ink.surface : Color.clear,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(selected ? Ink.line : .clear))
                .contentShape(Rectangle())
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    var adjustments: some View {
        VStack(spacing:8) {
            adjust("Height",value:$model.placement.heightOffset,range:-7...7,step:0.5,
                   reading:model.placement.heightOffset == 0 ? "0%" : String(format:"%+.1f%%",model.placement.heightOffset))
            adjust("Spacing",value:$model.placement.spread,range:0.8...1.2,step:0.01,
                   reading:"\(Int((model.placement.spread*100).rounded()))%")
            adjust("Size",value:$model.placement.labelScale,range:0.8...1.25,step:0.05,
                   reading:"\(Int((model.placement.labelScale*100).rounded()))%")
            HStack {
                segments {
                    ForEach([3,4],id:\.self) { count in
                        segment("\(count) cards",selected:model.previewHand == count) {
                            model.previewHand = count
                            if model.previewCount > 0 { model.preview(count) }
                        }
                    }
                }.frame(width:144)
                Spacer()
                Button("Reset") { model.placement = Placement() }.foregroundStyle(Ink.quiet)
                Button(model.previewCount == 0 ? "Preview" : "Stop") {
                    model.preview(model.previewCount == 0 ? model.previewHand : 0)
                }.buttonStyle(ControlButton())
            }
            Text("Switch to Hearthstone for a 15-second preview. You can click through the labels.")
                .font(.system(size:12)).foregroundStyle(Ink.quiet).fixedSize(horizontal:false,vertical:true)
        }.padding(.vertical,4)
    }

    private func adjust(_ name:String,value:Binding<Double>,range:ClosedRange<Double>,step:Double,reading:String) -> some View {
        HStack {
            Text(name).frame(width:56,alignment:.leading)
            Slider(value:value,in:range,step:step).controlSize(.small).accessibilityLabel(name)
            Text(reading).monospacedDigit().foregroundStyle(Ink.quiet).frame(width:52,alignment:.trailing)
        }.font(.system(size:12))
    }

    var connectButton: some View {
        Button(model.connecting && model.hand != nil ? "Checking…" : model.connected ? "Reconnect" : "Connect") {
            model.connect()
        }.buttonStyle(ControlButton(primary:!model.connected)).disabled(model.connecting)
    }
    private func notice(_ text:String) -> some View {
        Text(text).font(.system(size:12)).foregroundStyle(Ink.brass).fixedSize(horizontal:false,vertical:true)
    }

    @ViewBuilder func details(_ hand: Hand) -> some View {
        let used = model.stats?.used(hand) ?? []
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(model.subject?.identity.name ?? hand.deck.name)
                    .foregroundStyle(Ink.text).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength:8)
                Text("vs " + className(hand.opponent)).foregroundStyle(Ink.brass).fixedSize()
            }.font(.system(size:16,weight:.semibold))
            if let st = used.first {
                let common = st.filters
                Text("\(common.rank.title) · \(common.period.title) · Min. \(common.minimum) per card")
                    .foregroundStyle(Ink.text)
                if used.count == 1 {
                    Text("\(st.label) · \(st.games.formatted()) games")
                }
                let age = used.count == 1 ? st.updated.map { " · " + $0 } ?? "" : ""
                Text("HSGuru" + age + " · Impact in percentage points (pp)")
                if st.opponentClass == "any" { notice("All opponents · Insufficient class data") }
                if model.checkingMore { Text("Checking remaining cards…") }
            } else if let failure = model.failure { notice(failure) }
            else { Text(model.subject == nil ? "Identifying your deck…" : "Checking matchup samples…") }
        }.font(.system(size:12)).foregroundStyle(Ink.quiet).padding(.vertical,16)
        ForEach(Array(hand.ids.enumerated()),id:\.offset) { index,id in
            rule
            let source = model.stats?.source(id)
            let stat = source?.row(id)
            let verdict = model.stats.map { Verdict(id:id,advice:$0) }
            HStack(spacing:8) {
                Text(String(index+1)).font(.system(size:12)).monospacedDigit().foregroundStyle(Ink.quiet)
                VStack(alignment:.leading,spacing:4) {
                    Text(Card(id).name).fontWeight(.semibold).lineLimit(2)
                    if let n = stat?.mulliganCount {
                        let score = stat?.mulliganImpact.map { String(format:"%+.1f pp · ",$0) } ?? ""
                        Text(score + n.formatted() + (n == 1 ? " sample" : " samples"))
                            .font(.system(size:12)).monospacedDigit().foregroundStyle(Ink.quiet)
                    }
                    if used.count > 1, let source {
                        Text(source.label)
                            .font(.system(size:11)).foregroundStyle(Ink.quiet)
                    }
                }
                Spacer(minLength:0)
                if let verdict {
                    HStack(spacing:8) { verdict.icon; Text(verdict.call) }
                        .font(.system(size:13,weight:.semibold)).foregroundStyle(verdict.tint)
                        .frame(width:84,alignment:.leading).fixedSize()
                }
            }.padding(.vertical,8).frame(minHeight:56)
        }
        rule
        HStack(spacing:16) {
            if let s = model.subject {
                if used.count > 1 {
                    Menu("HSGuru sources") {
                        ForEach(used.indices,id:\.self) { i in
                            let table = used[i]
                            let query = Subject(identity:s.identity,deckID:s.deckID,filters:table.filters)
                            let label = table.label + " · " + table.games.formatted() + " games"
                            link(label + (table.updated.map { " · " + $0 } ?? "") + " ↗",query.link(for:hand,exact:table.deckId != nil,opponent:table.opponentClass))
                        }
                    }.menuStyle(.borderlessButton).fixedSize()
                } else {
                    let query = Subject(identity:s.identity,deckID:s.deckID,filters:used.first?.filters ?? s.filters)
                    let opponent = used.first?.opponentClass
                    if s.deckID != nil && opponent != "any" { link("Deck ↗",query.link(for:hand)) }
                    link("Archetype ↗",query.link(for:hand,exact:false,opponent:opponent))
                }
            }
            Spacer()
            if model.verification || model.connecting { connectButton }
            else if model.failure != nil { Button("Retry") { model.load(hand,preview:model.example) } }
            if model.example { Button("Back") { model.clear() } }
        }.font(.system(size:12,weight:.semibold)).padding(.top,16)
    }
    func link(_ title:String,_ url:URL) -> some View {
        Button(title) { NSWorkspace.shared.open(url) }.foregroundStyle(Ink.brass).help("Open HSGuru in your browser")
    }
}
