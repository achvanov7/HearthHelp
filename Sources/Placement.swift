import Foundation
import CoreGraphics

/// Game and display bounds in logical points. No pixels or screen recording needed.
struct Placement: Equatable {
    var heightOffset: Double = 0   // percent of playfield height, positive moves up
    var spread: Double = 1
    var labelScale: Double = 1

    static func playfield(quartz rect: CGRect, desktopTop: CGFloat,
                          fullScreen: Bool, resolution: CGSize?) -> CGRect {
        // Unity reports the drawable area, while Quartz includes the title bar.
        var chrome: CGFloat = fullScreen ? 0 : 22
        if !fullScreen, let resolution, resolution.width > 0, resolution.height > 0 {
            let difference = rect.height - rect.width * resolution.height / resolution.width
            if (0...40).contains(difference) { chrome = difference.rounded() }
        }
        return CGRect(x:rect.minX,y:desktopTop-rect.maxY,width:rect.width,height:rect.height-chrome)
    }

    /// The 3-card hand has wider gaps. At wide aspect ratios the board
    /// scales with height and stays centered, independent of the side gutters.
    func slots(in size: CGSize, count: Int) -> [CGRect] {
        guard [3,4].contains(count), size.width >= 480, size.height >= 300 else { return [] }
        let h = min(size.height, size.width * 0.75)
        let spacing = min(h * (count == 3 ? 0.315 : 0.272) * spread, size.width / CGFloat(count))
        let scale = min(max(h / 840, 0.82) * labelScale, 1.6, (spacing-8) / 190)
        let w = (190*scale).rounded()
        // Narrow labels stack the impact or sample line. Reserve headroom
        // before applying a vertical offset so the top stays on screen.
        let labelHeight = max((72*scale).rounded(), w < 104 ? 84 : 56)
        let bottom = max(labelHeight,(size.height - h)/2 + h * (0.296 - heightOffset/100))
        return (0..<count).map { i in
            let x = size.width / 2 + (CGFloat(i) - CGFloat(count-1)/2)*spacing
            return CGRect(x:(x-w/2).rounded(),y:(bottom-labelHeight).rounded(),width:w,height:labelHeight)
        }
    }
}
