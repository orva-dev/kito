import AppKit

@MainActor final class Guide {
    private var panel: NSPanel?
    private var expiry: Task<Void,Never>?
    private var previous: CGPoint?
    func clear() {
        expiry?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }
    func mark(_ frame: CGRect, kind: String = "pointer", note: String = "", seconds: Double = 5) async throws {
        clear()
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
        let rect = CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
        let middle = CGPoint(x: rect.midX,y: rect.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(middle) }) else { throw ControlError.stale }
        let window = NSPanel(contentRect: screen.frame, styleMask: [.nonactivatingPanel,.borderless], backing: .buffered, defer: false)
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        window.level = .statusBar
        window.isOpaque = false
        window.hasShadow = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        guard let view = window.contentView else { return }
        view.wantsLayer = true
        let area = rect.offsetBy(dx: -screen.frame.minX,dy: -screen.frame.minY).insetBy(dx: -3,dy: -3)
        let stroke = CAShapeLayer()
        let path = CGMutablePath()
        let blue = NSColor(srgbRed: 0.18, green: 0.62, blue: 0.97, alpha: 1)
        switch kind {
        case "circle": path.addEllipse(in: area)
        case "underline": path.move(to: area.origin); path.addLine(to: CGPoint(x:area.maxX,y:area.minY))
        case "arrow":
            let p = CGPoint(x:area.minX,y:area.midY)
            path.addLines(between: [CGPoint(x:p.x-48,y:p.y-30),p,CGPoint(x:p.x-13,y:p.y-1),p,CGPoint(x:p.x-5,y:p.y-13)])
        case "sketch":
            path.move(to: area.origin)
            path.addCurve(to: CGPoint(x:area.maxX,y:area.minY), control1: CGPoint(x:area.midX,y:area.minY-8), control2: CGPoint(x:area.midX,y:area.minY+6))
        case "pointer": path.addEllipse(in: CGRect(x:area.midX-9,y:area.midY-9,width:18,height:18))
        default: path.addRoundedRect(in: area, cornerWidth: 7, cornerHeight: 7)
        }
        stroke.path = path
        stroke.lineWidth = 2.5
        stroke.strokeColor = blue.cgColor
        stroke.fillColor = blue.withAlphaComponent(kind == "highlight" ? 0.22 : 0.04).cgColor
        stroke.lineCap = .round
        view.layer?.addSublayer(stroke)
        if !note.isEmpty {
            let text = NSTextField(labelWithString: String(note.prefix(55)))
            text.font = .systemFont(ofSize: 14, weight: .medium)
            text.textColor = .white
            text.sizeToFit()
            let w = min(text.frame.width+18, screen.frame.width)
            let chip = NSView(frame: CGRect(x:max(0,min(area.midX-w/2,screen.frame.width-w)), y:max(0,area.minY > 38 ? area.minY-36 : area.maxY+6), width:w,height:28))
            chip.wantsLayer = true
            chip.layer?.cornerRadius = 8
            chip.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.86).cgColor
            text.setFrameOrigin(CGPoint(x:9,y:5))
            chip.addSubview(text)
            view.addSubview(chip)
        }
        let point = CAShapeLayer()
        let shape = CGMutablePath()
        shape.addLines(between: [.zero,CGPoint(x:6,y:22),CGPoint(x:10,y:12),CGPoint(x:21,y:9)])
        shape.closeSubpath()
        point.path = shape
        point.fillColor = blue.cgColor
        point.strokeColor = NSColor.white.cgColor
        point.lineWidth = 1.8
        point.lineJoin = .round
        let end = CGPoint(x:area.midX,y:area.midY)
        point.position = end
        if !UserDefaults.standard.bool(forKey:"hidePointer") { view.layer?.addSublayer(point) }
        let from = previous.flatMap { screen.frame.contains($0) ? $0 : nil } ?? CGPoint(x:middle.x+50,y:middle.y-40)
        previous = middle
        let speed = UserDefaults.standard.double(forKey:"actionSpeed")
        let duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : min(0.48,0.12 + hypot(from.x-middle.x,from.y-middle.y)/3000) / max(0.5,min(2,speed == 0 ? 1 : speed))
        let move = CABasicAnimation(keyPath:"position")
        move.fromValue = CGPoint(x:from.x-screen.frame.minX,y:from.y-screen.frame.minY)
        move.toValue = end
        move.duration = duration
        move.timingFunction = CAMediaTimingFunction(name:.easeInEaseOut)
        point.add(move, forKey:"approach")
        panel = window
        window.orderFrontRegardless()
        expiry = Task { [weak self] in
            try? await Task.sleep(for:.seconds(seconds+duration))
            if !Task.isCancelled { self?.clear() }
        }
        try await Task.sleep(for:.seconds(duration))
    }
}
