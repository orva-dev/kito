import AppKit
import Carbon

extension Engine {
    func post(_ event: CGEvent?, pid: pid_t) throws {
        guard let event else { throw ControlError.uncertain }
        event.setIntegerValueField(.eventSourceUserData, value: 52751)
        event.postToPid(pid)
    }
    func key(_ code: CGKeyCode, _ pid: pid_t, _ token: UUID, flags: CGEventFlags = []) throws {
        try check(token,pid)
        for down in [true,false] {
            let event = CGEvent(keyboardEventSource:nil, virtualKey:code, keyDown:down)
            event?.flags = flags
            try post(event,pid:pid)
        }
    }
    func insert(_ text:String, _ pid:pid_t, _ token:UUID, focus: AXUIElement) async throws {
        let app = AXUIElementCreateApplication(pid)
        guard ["AXTextField","AXTextArea","AXComboBox"].contains(focus.string("AXRole")),
              !focus.sensitive, !text.isEmpty, text.count <= 500, text.rangeOfCharacter(from:.controlCharacters) == nil else { throw ControlError.blocked }
        for chunk in text {
            try check(token,pid)
            guard app.child("AXFocusedUIElement") == focus else { throw ControlError.stale }
            let units = Array(String(chunk).utf16)
            guard units.count <= 20 else { throw ControlError.blocked }
            for down in [true,false] {
                let event = CGEvent(keyboardEventSource:nil,virtualKey:0,keyDown:down)
                event?.flags = []
                event?.keyboardSetUnicodeString(stringLength:units.count,unicodeString:units)
                try post(event,pid:pid)
            }
            try await Task.sleep(for:.milliseconds(12))
        }
    }
    func perform(_ move:AgentMove, _ view:Observation, _ token:UUID) async throws {
        let pid = view.pid
        try check(token,pid)
        let app = AXUIElementCreateApplication(pid)
        let value = move.value ?? ""
        guard app.child("AXFocusedWindow") == view.window else { throw ControlError.stale }
        if move.action == "shortcut" {
            switch value {
            case "new": try key(45,pid,token,flags:.maskCommand)
            case "nextTab": try key(48,pid,token,flags:.maskControl)
            case "previousTab": try key(48,pid,token,flags:[.maskControl,.maskShift])
            case "find": try key(3,pid,token,flags:.maskCommand)
            case "back": try key(33,pid,token,flags:.maskCommand)
            default: throw ControlError.blocked
            }
            return
        }
        let node = try view.node(move.id)
        guard let rect = node.rect else { throw ControlError.stale }
        if !UserDefaults.standard.bool(forKey:"hidePointer") {
            try await guide.mark(rect,seconds:0.28)
        }
        try check(token,pid)
        guard app.child("AXFocusedWindow") == view.window, node.element.boundsAX == rect,
              node.label == node.element.summary, !node.element.sensitive, app.child("AXFocusedUIElement")?.sensitive != true else { throw ControlError.stale }
        switch move.action {
        case "focus":
            guard node.element.string("AXRole") == "AXWindow",
                  AXUIElementPerformAction(node.element,"AXRaise" as CFString) == .success else { throw ControlError.uncertain }
        case "type":
            try await insert(value,pid,token,focus:node.element)
        case "select":
            guard !value.isEmpty, ["AXTextField","AXTextArea","AXStaticText"].contains(node.element.string("AXRole")) else { throw ControlError.blocked }
            let range = (node.element.string("AXValue") as NSString).range(of:value)
            var cf = CFRange(location:range.location,length:range.length)
            guard range.location != NSNotFound, let selection = AXValueCreate(.cfRange,&cf),
                  AXUIElementSetAttributeValue(node.element,"AXSelectedTextRange" as CFString,selection) == .success else { throw ControlError.uncertain }
        case "click","double","secondary","drag","scroll":
            if move.action == "click" {
                let result = AXUIElementPerformAction(node.element,"AXPress" as CFString)
                if result == .success { return }
                guard result == .actionUnsupported || result == .notImplemented else { throw ControlError.uncertain }
            }
            func hit(_ node:ControlNode) throws -> CGPoint {
                guard let bounds = node.rect, node.element.boundsAX == bounds,
                      node.element.summary == node.label else { throw ControlError.stale }
                var element: AXUIElement?
                guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(),Float(bounds.midX),Float(bounds.midY),&element) == .success,
                      element == node.element else { throw ControlError.stale }
                return CGPoint(x:bounds.midX,y:bounds.midY)
            }
            let start = try hit(node)
            if move.action == "scroll" {
                guard ["up","down"].contains(value) else { throw ControlError.blocked }
                let event = CGEvent(scrollWheelEvent2Source:nil,units:.line,wheelCount:1,wheel1:value == "up" ? 5 : -5,wheel2:0,wheel3:0)
                event?.location = start
                try post(event,pid:pid)
                return
            }
            let right = move.action == "secondary"
            func mouse(_ type:CGEventType, _ pt:CGPoint, _ count:Int64) throws {
                let event = CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:pt,mouseButton:right ? .right : .left)
                event?.setIntegerValueField(.mouseEventClickState,value:count)
                try post(event,pid:pid)
            }
            if move.action == "drag" {
                let end = try hit(view.node(move.to))
                try mouse(.leftMouseDown,start,1)
                var point = start
                defer { try? mouse(.leftMouseUp,point,1) }
                for i in 1...20 {
                    try check(token,pid)
                    let t = CGFloat(i)/20
                    point = CGPoint(x:start.x+(end.x-start.x)*t,y:start.y+(end.y-start.y)*t)
                    try mouse(.leftMouseDragged,point,1)
                    try await Task.sleep(for:.milliseconds(12))
                }
            } else {
                for click in Int64(1)...(move.action == "double" ? 2 : 1) {
                    try check(token,pid)
                    try mouse(right ? .rightMouseDown : .leftMouseDown,start,click)
                    try mouse(right ? .rightMouseUp : .leftMouseUp,start,click)
                }
            }
        default: throw ControlError.blocked
        }
    }
}
