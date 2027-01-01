import SwiftUI
@main struct Render {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let s = Session()
        for i in 0...3 {
            s.expanded = i != 2
            if i == 3 {s.report("com.apple.Notes\nСоздать заметку\nСписок покупок",.confirming)}
            let view = Bar(s:s,voice:s.voice).frame(width:480,height:i == 3 ? 260:100).environment(\.colorScheme,i == 1 ? .dark:.light).background(i == 1 ? Color.black:Color.gray.opacity(0.3))
            let host = NSHostingView(rootView:view)
            host.frame = CGRect(x:0,y:0,width:480,height:i == 3 ? 260:100)
            host.layoutSubtreeIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in:host.bounds) else {throw CocoaError(.fileWriteUnknown)}
            host.cacheDisplay(in:host.bounds,to:rep)
            try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"work/host\(i).png"))
        }
    }
}
