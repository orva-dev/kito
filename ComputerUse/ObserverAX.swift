import AppKit
import Carbon
import ScreenCaptureKit
import ImageIO
import UniformTypeIdentifiers

func agentText(_ ru: String, _ en: String) -> String {
    UserDefaults.standard.bool(forKey: "english") ? en : ru
}
struct ControlError: LocalizedError {
    let errorDescription: String?
    init(_ ru: String, _ en: String) { errorDescription = agentText(ru, en) }
    static var blocked: Self { Self("Защищённое или исключённое окно", "Protected or excluded window") }
    static var stale: Self { Self("Окно или элемент изменился", "Window or control changed") }
    static var denied: Self { Self("Разреши Kito универсальный доступ в настройках конфиденциальности", "Enable Kito in Privacy & Security → Accessibility") }
    static var uncertain: Self { Self("Не удалось подтвердить результат. Проверь окно", "Could not verify the result. Check the window") }
}

extension AXUIElement {
    func attribute(_ name: String) -> CFTypeRef? {
        var result: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &result) == .success else { return nil }
        return result
    }
    func string(_ key: String) -> String { attribute(key) as? String ?? "" }
    func child(_ key: String) -> AXUIElement? {
        guard let value = attribute(key), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }
    var boundsAX: CGRect? {
        guard let origin = attribute("AXPosition"), let size = attribute("AXSize"),
              CFGetTypeID(origin) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero, dimensions = CGSize.zero
        guard AXValueGetValue(origin as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &dimensions),
              dimensions.width > 0, dimensions.height > 0 else { return nil }
        return CGRect(origin: point, size: dimensions)
    }
    var sensitive: Bool {
        let labels = ["AXSubrole","AXIdentifier","AXTitle","AXDescription","AXPlaceholderValue"].map(string).joined(separator: " ").lowercased()
        return ["securetextfield","password","парол","otpcode","one-time","verification code","passcode","код подтверждения","код из смс","security code","api key","api-ключ"].contains { labels.contains($0) }
    }
    var summary: String {
        let role = string("AXRole")
        let value = ["AXStaticText","AXButton","AXRadioButton","AXCheckBox","AXLink","AXHeading"].contains(role) ? attribute("AXValue").map { String(describing: $0) } ?? "" : ""
        return String([role,string("AXTitle"),string("AXDescription"),value].filter { !$0.isEmpty }.joined(separator: " ").prefix(180))
    }
}

struct ControlNode {
    let element: AXUIElement
    let label: String
    let rect: CGRect?
}
struct Observation {
    let pid: pid_t
    let window: AXUIElement
    let nodes: [ControlNode]
    let selected: String
    var context: String { nodes.enumerated().map { "\($0.offset) \($0.element.label)" }.joined(separator: "\n") }
    func node(_ id: Int?) throws -> ControlNode {
        guard let id, nodes.indices.contains(id) else { throw ControlError.stale }
        return nodes[id]
    }
}

actor ObserverAX {
    func read(_ pid: pid_t, selection: Bool = false) throws -> Observation {
        try Task.checkCancellation()
        guard AXIsProcessTrusted() else { throw ControlError.denied }
        guard !IsSecureEventInputEnabled() else { throw ControlError.blocked }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.16)
        guard let win = app.child("AXFocusedWindow") ?? app.child("AXMainWindow") else { throw ControlError.stale }
        let focus = app.child("AXFocusedUIElement")
        if focus?.sensitive == true { throw ControlError.blocked }
        let selected = selection ? String((focus?.string("AXSelectedText") ?? "").prefix(700)) : ""
        var queue = [win] + (app.attribute("AXWindows") as? [AXUIElement] ?? []).filter { !CFEqual($0,win) }.prefix(10)
        if let menu = app.child("AXMenuBar") { queue.append(menu) }
        var result = [ControlNode]()
        let deadline = ProcessInfo.processInfo.systemUptime + 2.5
        var seen = Set<AXUIElement>()
        while !queue.isEmpty && seen.count < 240 {
            try Task.checkCancellation()
            guard ProcessInfo.processInfo.systemUptime < deadline else { throw ControlError.uncertain }
            let item = queue.removeFirst()
            if !seen.insert(item).inserted { continue }
            if item.sensitive { throw ControlError.blocked }
            let label = item.summary
            let role = item.string("AXRole")
            if !label.isEmpty && (role != "AXGroup" || label != role) {
                result.append(.init(element: item, label: label, rect: item.boundsAX))
            }
            if role == "AXWindow" && !CFEqual(item,win) { continue }
            if role == "AXMenuBarItem" { continue }
            if let children = item.attribute("AXChildren") as? [AXUIElement] {
                queue.append(contentsOf: children.prefix(max(0, 300 - queue.count)))
            }
        }
        guard !result.isEmpty else { throw ControlError.stale }
        return Observation(pid: pid, window: win, nodes: result, selected: selected)
    }

    func capture(_ view: Observation) async throws -> Data {
        guard CGPreflightScreenCaptureAccess() else {
            throw ControlError("Разреши запись экрана или отключи показ окна", "Allow Screen Recording or disable window sharing")
        }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        try Task.checkCancellation()
        guard !IsSecureEventInputEnabled(), let bounds = view.window.boundsAX,
              let window = content.windows.first(where: {
                  $0.owningApplication?.processID == view.pid && $0.windowLayer == 0 &&
                  abs($0.frame.minX - bounds.minX) < 2 && abs($0.frame.minY - bounds.minY) < 2 &&
                  abs($0.frame.width - bounds.width) < 2 && abs($0.frame.height - bounds.height) < 2
              }) else { throw ControlError.stale }
        let profile = ProcessInfo.processInfo.thermalState.rawValue >= 2 ? 1 : UserDefaults.standard.integer(forKey: "profile")
        let scale = min(2, (profile == 1 ? 800 : profile == 2 ? 1600 : 1200) / max(bounds.width,bounds.height))
        let config = SCStreamConfiguration()
        config.width = max(2,Int(bounds.width * scale))
        config.height = max(2,Int(bounds.height * scale))
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        let image = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: window), configuration: config)
        try Task.checkCancellation()
        let output = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { throw ControlError.uncertain }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: profile == 1 ? 0.55 : 0.78] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw ControlError.uncertain }
        return output as Data
    }
}
