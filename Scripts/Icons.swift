import AppKit

// Draw the opening hand on a 100-unit grid. The menu bar needs its own
// silhouette so its gaps survive a 1x display and either menu bar tint.
struct HandMark {
    let ctx: CGContext

    func color(_ rgb: Int) -> CGColor {
        CGColor(srgbRed:CGFloat(rgb >> 16)/255, green:CGFloat((rgb >> 8) & 255)/255,
                blue:CGFloat(rgb & 255)/255, alpha:1)
    }
    func fill(_ path: CGPath, _ rgb: Int) {
        ctx.addPath(path)
        ctx.setFillColor(color(rgb))
        ctx.fillPath()
    }
    func stroke(_ path: CGPath, _ rgb: Int, _ width: CGFloat) {
        ctx.addPath(path)
        ctx.setStrokeColor(color(rgb))
        ctx.setLineWidth(width)
        ctx.strokePath()
    }
    func shade(_ path: CGPath, _ colors: [Int], from: CGPoint, to: CGPoint) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let gradient = CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),
                                  colors:colors.map(color) as CFArray, locations:nil)!
        ctx.drawLinearGradient(gradient, start:from, end:to, options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        ctx.restoreGState()
    }
    func polygon(_ points: [(CGFloat,CGFloat)]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between:points.map { CGPoint(x:$0.0,y:$0.1) })
        p.closeSubpath()
        return p
    }
    func roundRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h), cornerWidth:radius,cornerHeight:radius,transform:nil)
    }

    // The curl finishes in a broad arrow pointing back into the hand.
    func redrawArrow(width:CGFloat = 5) {
        let p = CGMutablePath()
        p.move(to:CGPoint(x:1.5,y:2))
        p.addCurve(to:CGPoint(x:-6,y:-2),control1:CGPoint(x:2,y:-2),control2:CGPoint(x:-3,y:-4))
        p.addCurve(to:CGPoint(x:3,y:10),control1:CGPoint(x:-12,y:4),control2:CGPoint(x:-5,y:12))
        p.addCurve(to:CGPoint(x:5,y:-16),control1:CGPoint(x:18,y:7),control2:CGPoint(x:18,y:-12))
        p.addCurve(to:CGPoint(x:-17,y:-6),control1:CGPoint(x:-4,y:-19),control2:CGPoint(x:-14,y:-14))
        ctx.addPath(p)
        ctx.setLineCap(.round)
        ctx.setLineWidth(width)
        ctx.strokePath()
        ctx.addPath(polygon([(-22,-11),(-12,-5),(-22,1)]))
        ctx.fillPath()
    }

    func template() {
        for sign: CGFloat in [-1,1] {
            ctx.saveGState()
            ctx.translateBy(x:50+sign*20,y:55)
            ctx.rotate(by:sign*0.32)
            fill(roundRect(-20,-33,40,66,6),0)
            ctx.restoreGState()
        }
        ctx.setBlendMode(.clear)
        fill(roundRect(14,0,72,99,12),0)
        ctx.setBlendMode(.normal)
        fill(roundRect(21,6,58,86,8),0)
        ctx.translateBy(x:53,y:52)
        ctx.scaleBy(x:1.24,y:1.24)
        ctx.setBlendMode(.clear)
        redrawArrow(width:6)
    }

    func cards(detailed: Bool) {
        ctx.setLineJoin(.round)
        let brass = [0xffedac,0xf4bd60,0xbb6827,0xffda80]
        for sign: CGFloat in [-1,1] {
            ctx.saveGState()
            ctx.translateBy(x:50+sign*15,y:53)
            ctx.rotate(by:sign*0.35)
            let back = roundRect(-23,-35,46,70,5)
            fill(back,0x42200e)
            shade(roundRect(-22,-34,44,68,4),brass,from:CGPoint(x:-12,y:-34),to:CGPoint(x:14,y:36))
            shade(roundRect(-19,-31,38,62,2),[0x39658d,0x102844],from:CGPoint(x:0,y:-30),to:CGPoint(x:0,y:26))
            if detailed {
                stroke(roundRect(-16,-28,32,56,1),0xc79952,0.9)
                fill(polygon([(12*sign,-24),(16*sign,-18),(12*sign,-12),(8*sign,-18)]),0xebbd6a)
            }
            ctx.restoreGState()
        }

        ctx.saveGState()
        ctx.translateBy(x:50,y:46)
        let front = roundRect(-26,-40,52,80,6)
        stroke(front,0x160f12,4)
        shade(front,brass,from:CGPoint(x:-15,y:-39),to:CGPoint(x:15,y:41))
        shade(roundRect(-22,-36,44,72,3),[0x295288,0x101e3e,0x263d67],
              from:CGPoint(x:0,y:-36),to:CGPoint(x:0,y:36))
        if detailed {
            stroke(roundRect(-19,-33,38,66,2),0xb58748,0.9)
            for sign:CGFloat in [-1,1] {
                for side:CGFloat in [-1,1] {
                    fill(polygon([(side*22,sign*36),(side*10,sign*36),(side*22,sign*24)]),0xf5bf66)
                    fill(polygon([(side*21,sign*34),(side*15,sign*34),(side*21,sign*28)]),0x985025)
                }
            }
        }
        for sign: CGFloat in [-1,1] {
            fill(polygon([(0,sign*35),(-5,sign*29),(0,sign*23),(5,sign*29)]),0xffda80)
        }
        let rim = polygon([(0,-26),(10,-21),(21,-12),(28,0),(21,12),(10,21),(0,26),
                           (-10,21),(-21,12),(-28,0),(-21,-12),(-10,-21)])
        stroke(rim,0x633614,2)
        shade(rim,brass,from:CGPoint(x:-6,y:-24),to:CGPoint(x:7,y:23))
        let stone = roundRect(-21,-21,42,42,21)
        stroke(stone,0x673914,2)
        shade(stone,[0x42ceff,0x067ad0,0x092764],from:CGPoint(x:-9,y:-19),to:CGPoint(x:8,y:19))
        if detailed { stroke(stone,0x6ce4ff,0.9) }
        ctx.translateBy(x:2,y:2)
        ctx.scaleBy(x:0.91,y:0.91)
        ctx.setStrokeColor(color(0xe1fcff))
        ctx.setFillColor(color(0xe1fcff))
        redrawArrow()
        ctx.restoreGState()
    }

    func appIcon(pixels:Int) {
        let tile = roundRect(9,9,82,82,19)
        ctx.saveGState()
        ctx.setShadow(offset:CGSize(width:0,height:-CGFloat(pixels)*0.018),
                      blur:CGFloat(pixels)*0.035,color:CGColor(gray:0,alpha:0.35))
        fill(tile,0x13203a)
        ctx.restoreGState()
        shade(tile,[0x354462,0x16223a,0x091322],from:CGPoint(x:50,y:9),to:CGPoint(x:50,y:91))
        stroke(tile,0x50607a,0.45)
        ctx.translateBy(x:13,y:13)
        ctx.scaleBy(x:0.74,y:0.74)
        cards(detailed:pixels >= 128)
    }
}

func render(_ file:String, pixels:Int, draw:(HandMark)->Void) throws {
    let ctx = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:0,
                        space:CGColorSpace(name:CGColorSpace.sRGB)!,
                        bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x:0,y:CGFloat(pixels))
    ctx.scaleBy(x:CGFloat(pixels)/100,y:-CGFloat(pixels)/100)
    draw(HandMark(ctx:ctx))
    let bitmap = NSBitmapImageRep(cgImage:ctx.makeImage()!)
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+file+".png"))
}

for scale in [1,2] {
    let suffix = scale == 1 ? "" : "@2x"
    try render("HearthHand"+suffix,pixels:44*scale) { $0.cards(detailed:false) }
    try render("HearthHandTemplate"+suffix,pixels:18*scale) { $0.template() }
    for size in [16,32,128,256,512] {
        let file = "HearthHelp.iconset/icon_\(size)x\(size)" + suffix
        try render(file,pixels:size*scale) { $0.appIcon(pixels:size*scale) }
    }
}
