import SwiftUI
import AppKit

@main @MainActor struct OverlayChecks {
    static func save<V: View>(_ view: V, _ name: String, scale:CGFloat = 2) throws {
        let host = NSHostingView(rootView:view)
        let size = host.fittingSize
        host.frame = CGRect(origin:.zero,size:size)
        host.layoutSubtreeIfNeeded()
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width*scale),
                    pixelsHigh:Int(size.height*scale),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,
                    isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        rep.size = size
        host.cacheDisplay(in:host.bounds,to:rep)
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+name+".png"))
    }
    static func checkHeader(_ model: Model) {
        let host = NSHostingView(rootView:Panel(model:model))
        let panel = NSPanel(contentRect:CGRect(origin:.zero,size:host.fittingSize),
                              styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isMovable = true
        panel.isMovableByWindowBackground = false
        panel.contentView = host
        host.layoutSubtreeIfNeeded()
        func hit(_ x:CGFloat, _ fromTop:CGFloat) -> PanelDragHandle.DragView? {
            let point = NSPoint(x:x,y:host.frame.height-fromTop)
            return host.hitTest(host.superview!.convert(point,from:nil)) as? PanelDragHandle.DragView
        }
        guard let handle = hit(100,40), handle.acceptsFirstMouse(for:nil),
              hit(36,40) != nil, hit(310,40) != nil, hit(340,40) == nil, hit(100,112) == nil
        else { fatalError("Panel drag area must cover the header but exclude buttons and settings") }
        panel.setFrameTopLeftPoint(NSPoint(x:200,y:NSScreen.main!.visibleFrame.maxY - 80))
        let start = panel.frame.origin
        func event(_ type:NSEvent.EventType, x:CGFloat, y:CGFloat) -> NSEvent {
            NSEvent.mouseEvent(with:type,location:NSPoint(x:x,y:host.frame.height-y),
                modifierFlags:[],timestamp:0,windowNumber:panel.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
        }
        handle.mouseDown(with:event(.leftMouseDown,x:100,y:40))
        handle.mouseDragged(with:event(.leftMouseDragged,x:145,y:65))
        handle.mouseUp(with:event(.leftMouseUp,x:100,y:40))
        precondition(panel.frame.origin == NSPoint(x:start.x+45,y:start.y-25))
        handle.mouseDragged(with:event(.leftMouseDragged,x:120,y:30))
        precondition(panel.frame.origin == NSPoint(x:start.x+45,y:start.y-25))
    }
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        guard let mark = NSImage(named:"HearthHand"), let menu = NSImage(named:"HearthHandTemplate") else {
            fatalError("Missing HearthHelp artwork")
        }
        precondition(mark.size == NSSize(width:44,height:44))
        precondition(menu.size == NSSize(width:18,height:18) && menu.isTemplate)
        let menuBar = HStack(spacing:0) {
            ForEach([false,true],id:\.self) { dark in
                Image(nsImage:menu).renderingMode(.template)
                    .foregroundStyle(dark ? .white : .black)
                    .frame(width:44,height:28).background(dark ? Color.black : Color.white)
            }
        }
        try save(menuBar,"menu-bar")
        try save(menuBar,"menu-bar-1x",scale:1)
        let suite = "HearthHelp.test." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        let model = Model(defaults:defaults)
        precondition(model.selection == FilterSelection())
        let hud = Overlay(model:model)
        precondition(hud.glass.ignoresMouseEvents && !hud.glass.canBecomeKey && !hud.glass.canBecomeMain)
        precondition(!hud.glass.isOpaque && !hud.glass.isVisible)
        var size = CGSize(width:1512,height:846)
        print("Hearthstone running",GameWindow.app() != nil)
        if let game = GameWindow.app(),
           let frame = GameWindow.frame(pid:game.processIdentifier,resolution:GameWindow.resolution()) {
            print("Detected game frame",frame)
            size = frame.size
        }
        hud.glass.setFrame(CGRect(origin:.zero,size:size),display:false)
        precondition(hud.glass.contentView?.bounds.size == size)
        checkHeader(model)
        try save(Panel(model:model),"settings")
        model.selection = FilterSelection(rank:.init("top_legend","Top 1k"),period:.latest)
        model.selection.minimum = 35
        precondition(Model(defaults:defaults).selection == model.selection)
        model.selection.minimum = 50
        try save(Panel(model:model),"filters")
        model.expanded = true
        try save(Panel(model:model),"alignment")
        let hand = Hand(deck:Deck(name:"Harold Warlock",code:""),opponent:"PRIEST",ids:["JAIL_511","CATA_190h","JAIL_513"])
        let values = zip(Verdict.preview(count:3),[1197,442,1040]).map { pair in
            Stat(cardId:nil,dbfId:nil,cardName:pair.0.name,mulliganImpact:pair.0.impact,mulliganCount:pair.1)
        }
        let filters = GuruFilters(rank:model.selection.rank,period:.init("patch_37.2.2","37.2.2"),coin:false,minimum:50,allowPooling:true)
        let subject = Subject(identity:Identity(name:hand.deck.name,deckcode:"",archetype:hand.deck.name),deckID:12,filters:filters)
        var mixed = Advice(Stats(deckId:12,games:3000,updated:nil,opponentClass:"PRIEST",rows:[values[0]],filters:filters),for:hand)
        mixed.add(Stats(deckId:nil,games:4200,updated:nil,opponentClass:"PRIEST",rows:Array(values.prefix(2)),filters:filters))
        mixed.add(Stats(deckId:nil,games:5497,updated:nil,opponentClass:"PRIEST",rows:values,filters:filters.bothPositions))
        var offer = Offer(hand:hand,selection:model.selection,anyClass:false,example:true)
        func fixture() -> Model {
            Model(defaults:defaults,lookup:LookupState(offer:offer,subject:subject,advice:mixed,phase:.complete))
        }
        precondition(Verdict(mixed.cards[2]).call == "Replace")
        let labelsForHand = mixed.cards.map(Verdict.init)
        precondition(labelsForHand.map(\.source) == [.deck,.archetype,.archetype])
        precondition(labelsForHand.map(\.samples) == [1197,442,1040])
        precondition(labelsForHand.map(\.position) == ["Going First","Going First","Both positions"])
        let coin = GuruFilters(rank:filters.rank,period:filters.period,coin:true,minimum:500)
        let thin = Advice(Stats(deckId:nil,games:1000,updated:nil,opponentClass:"PRIEST",rows:[values[1]],filters:coin),for:hand)
        let low = Verdict(thin.cards[1])
        precondition(low.source == .archetype)
        precondition(low.samples == 442 && low.position == "On Coin" && low.call == "Low data" && low.impact == nil)
        let absent = Verdict(thin.cards[0])
        precondition(absent.source == nil)
        precondition(absent.samples == nil && absent.position == nil && absent.call == "No data")
        let example = fixture()
        checkHeader(example)
        try save(Panel(model:example),"details")
        offer.example = false
        try save(HandHUD(model:fixture()).frame(width:size.width,height:size.height),"three",scale:1)
        let partial = Advice(mixed.inspected[0],for:hand)
        let stopped = Model(defaults:defaults,lookup:LookupState(offer:offer,subject:subject,advice:partial,
                            phase:.failed(GuruError.verify),access:.verificationRequired))
        try save(Panel(model:stopped),"partial-panel",scale:1)
        try save(HandHUD(model:stopped).frame(width:960,height:540),"partial-hud",scale:1)
        model.previewCount = 4
        try save(HandHUD(model:model).frame(width:size.width,height:size.height),"four",scale:1)
        let compact = CGSize(width:960,height:540)
        try save(HandHUD(model:model).frame(width:compact.width,height:compact.height),"compact",scale:1)
        let tiny = CGSize(width:480,height:300)
        try save(HandHUD(model:model).frame(width:tiny.width,height:tiny.height),"tiny",scale:2)
        for field in [size,compact,CGSize(width:800,height:450),CGSize(width:480,height:300)] {
            let slots = Placement().slots(in:field,count:4)
            for (rect,verdict) in zip(slots,Verdict.preview(count:4)) {
                let label = NSHostingView(rootView:CardLabel(value:verdict,size:rect.size))
                let fitted = label.fittingSize
                precondition(fitted.width == rect.width && fitted.height <= rect.maxY)
            }
        }
        let labels = HStack(spacing:22) {
            ForEach(Array(labelsForHand.enumerated()),id:\.offset) { _,v in CardLabel(value:v) }
        }.padding(10)
        let renderer = ImageRenderer(content:labels)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { fatalError("Cannot render the label preview") }
        try NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])!
            .write(to:URL(fileURLWithPath:".build/labels.png"))
        print("Header hit testing and window movement, per-card sources, click-through and non-activating HUD checks passed")
    }
}
