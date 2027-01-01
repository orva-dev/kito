import SwiftUI

enum MotionTokens {
    static let appear = Animation.spring(duration: 0.34, bounce: 0.09)
    static let expand = Animation.spring(duration: 0.36, bounce: 0.06)
    static let shrink = Animation.spring(duration: 0.27, bounce: 0)
    static let dismiss = Animation.easeOut(duration: 0.21)
    static let hover = Animation.easeOut(duration: 0.13)
    static let press = Animation.easeOut(duration: 0.09)
    static let compact: CGFloat = 184, wide: CGFloat = 444, height: CGFloat = 44, expanded: CGFloat = 56
    static let radius: CGFloat = 22
}
enum Phase: String {
    case hidden, appearing, idle, listening, voiceDetected, transcribing, thinking, observing, planning, executing, speaking, waitingForUser, confirming, interrupted, paused, completed, error, disconnected, dismissing
}
struct Manta: View {
    var phase: Phase = .idle
    var energy: Double = 0
    var ink: Color = .white
    var animated = true
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let still = reduced || !animated || phase == .hidden
        TimelineView(.animation(minimumInterval: phase == .idle ? 1/15 : 1/60, paused: still)) { frame in
            let t = still ? 0 : frame.date.timeIntervalSinceReferenceDate
            let beat = sin(t * 2.6)
            let tilt: Double = phase == .thinking ? 9 : phase == .error ? -12 : phase == .executing ? 17 : 0
            let bend = still ? 0 : beat * 3 - min(1, energy) * 12
            let blink = t.truncatingRemainder(dividingBy: 5.7) > 5.53
            Canvas { c, size in
                c.scaleBy(x:size.width/100, y:size.height/100)
                var p = Path()
                p.move(to:CGPoint(x:50,y:12))
                p.addCurve(to:.init(x:95,y:37+bend),control1:.init(x:63,y:12),control2:.init(x:72,y:33+bend))
                p.addCurve(to:.init(x:73,y:64),control1:.init(x:105,y:39+bend),control2:.init(x:80,y:61))
                p.addCurve(to:.init(x:27,y:64),control1:.init(x:58,y:71),control2:.init(x:42,y:71))
                p.addCurve(to:.init(x:5,y:37+bend),control1:.init(x:20,y:61),control2:.init(x:-5,y:39+bend))
                p.addCurve(to:.init(x:50,y:12),control1:.init(x:28,y:33+bend),control2:.init(x:37,y:12))
                p.closeSubpath()
                c.fill(p,with:.color(ink))
                var tail = Path()
                tail.move(to:.init(x:48,y:65))
                tail.addQuadCurve(to:.init(x:69+beat*4,y:90),control:.init(x:48,y:88))
                tail.addQuadCurve(to:.init(x:53,y:65),control:.init(x:54,y:83))
                c.fill(tail,with:.color(ink))
                c.blendMode = .destinationOut
                let h: Double = blink || phase == .paused ? 2 : phase == .listening ? 15 : 12
                for x in [35.0,57.0] { c.fill(Path(roundedRect:CGRect(x:x+tilt/6,y:43-h/2,width:8,height:h),cornerRadius:4),with:.color(.black)) }
            }.rotationEffect(.degrees(still ? 0 : tilt))
             .offset(y:still ? 0 : (phase == .completed ? -2 : beat))
        }
    }
}
