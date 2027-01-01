import AppKit

extension Engine {
    func builtin(_ command:String, intent:String, token:UUID, confirm:(String) async -> Bool) async throws -> String? {
        let showPrefixes = ["обведи ", "покажи кнопку ", "highlight ", "circle ", "underline ", "подчеркни "]
        if let prefix = showPrefixes.first(where: { command.hasPrefix($0) }),
           let pid = workspace.frontmostApplication?.processIdentifier {
            let target = command.dropFirst(prefix.count).trimmingCharacters(in:.punctuationCharacters.union(.whitespacesAndNewlines))
            if !target.isEmpty && !["эту кнопку","this button"].contains(target) {
                let view = try await observe(pid,token)
                let matches = view.nodes.filter { node in
                    node.rect != nil && node.label.lowercased().contains(target) && !node.label.hasPrefix("AXWindow ")
                }
                if let item = matches.min(by:{ $0.label.count < $1.label.count }), let frame = item.rect {
                    let style = ["обведи ","circle "].contains(prefix) ? "circle" : ["подчеркни ","underline "].contains(prefix) ? "underline" : "arrow"
                    try await guide.mark(frame,kind:style)
                    try check(token,pid)
                    return agentText("Показал элемент","Control highlighted")
                }
            }
        }
        if ["создай документ", "создай новый документ", "create a document", "create a new document"].contains(command) {
            guard await confirm(agentText("Создать документ в TextEdit?", "Create a TextEdit document?")) else { throw CancellationError() }
            let pid = try await open("com.apple.TextEdit",token:token)
            try await Task.sleep(for:.milliseconds(380))
            try check(token,pid)
            let app = AXUIElementCreateApplication(pid)
            let old = app.child("AXFocusedWindow")
            try key(45,pid,token,flags:.maskCommand)
            try await Task.sleep(for:.milliseconds(400))
            let view = try await observe(pid,token)
            guard view.window != old, app.child("AXFocusedUIElement")?.string("AXRole") == "AXTextArea" else { throw ControlError.uncertain }
            return agentText("Создан новый документ","Created a new document")
        }
        if command.hasPrefix("открой файл ") || command.hasPrefix("open file ") {
            let prefix = command.hasPrefix("open") ? "open file " : "открой файл "
            let raw = intent.dropFirst(prefix.count).trimmingCharacters(in:.whitespacesAndNewlines)
            let path = (raw as NSString).expandingTildeInPath
            let url = URL(fileURLWithPath:path).resolvingSymlinksInPath()
            let preview = ["png","jpg","jpeg","pdf","webp","heic"].contains(url.pathExtension.lowercased())
            guard path.hasPrefix("/"), preview || ["txt","md","rtf"].contains(url.pathExtension.lowercased()),
                  url.path.hasPrefix(NSHomeDirectory() + "/"), !url.pathComponents.contains(where: { $0.hasPrefix(".") }),
                  FileManager.default.isReadableFile(atPath:url.path) else { throw ControlError.blocked }
            guard await confirm(agentText("Открыть файл?", "Open file?") + "\n" + url.path) else { throw CancellationError() }
            let pid = try await open(preview ? "com.apple.Preview" : "com.apple.TextEdit",url:url,token:token)
            try await Task.sleep(for:.milliseconds(540))
            let view = try await observe(pid,token)
            guard let file = URL(string:view.window.string("AXDocument")), file.standardizedFileURL == url.standardizedFileURL else { throw ControlError.uncertain }
            return url.lastPathComponent
        }
        let names = ["калькулятор":"com.apple.calculator","calculator":"com.apple.calculator","safari":"com.apple.Safari","сафари":"com.apple.Safari","finder":"com.apple.finder","файндер":"com.apple.finder","заметки":"com.apple.Notes","notes":"com.apple.Notes","настройки":"com.apple.systempreferences","system settings":"com.apple.systempreferences","xcode":"com.apple.dt.Xcode","текстовый редактор":"com.apple.TextEdit","textedit":"com.apple.TextEdit"]
        let phrase = command.replacingOccurrences(of:"^(открой|запусти|open|launch) +",with:"",options:.regularExpression)
        if phrase != command, let bundle = names[phrase] {
            _ = try await open(bundle,token:token)
            return agentText("Приложение открыто","Application opened")
        }
        if let match = try command.wholeMatch(of: Regex(#"(?:открой калькулятор и |open calculator and )?(?:посчитай |вычисли |calculate )?([0-9]{1,6}) *(?:умножить на|умножь на|times|[×*xх]) *([0-9]{1,6})"#)),
           let left = match[1].substring.flatMap({Int($0)}),
           let right = match[2].substring.flatMap({Int($0)}) {
            let pid = try await open("com.apple.calculator", token:token)
            try await Task.sleep(for:.milliseconds(460))
            let original = try await observe(pid,token)
            let digits: [Character:CGKeyCode] = ["0":82,"1":83,"2":84,"3":85,"4":86,"5":87,"6":88,"7":89,"8":91,"9":92,"*":67,"=":81]
            try key(71,pid,token)
            for char in "\(left)*\(right)=" {
                try await Task.sleep(for:.milliseconds(65))
                guard let code = digits[char], original.window == AXUIElementCreateApplication(pid).child("AXFocusedWindow") else { throw ControlError.stale }
                try key(code,pid,token)
            }
            let expected = String(left*right)
            for _ in 0..<6 {
                try await Task.sleep(for:.milliseconds(180))
                let result = try await observe(pid,token)
                for node in result.nodes where ["AXStaticText","AXTextField","AXTextArea","AXGroup"].contains(node.element.string("AXRole")) {
                    let values = [node.element.string("AXValue"),node.element.string("AXDescription")]
                    if values.contains(where:{ $0.filter { !" ,\u{00A0}\u{202F}".contains($0) } == expected }) {
                        return "\(left) × \(right) = \(expected)"
                    }
                }
            }
            throw ControlError.uncertain
        }
        if (command.contains("сафари") || command.contains("safari")) && command.contains("apple") &&
            (command.contains("официальный сайт") || command.contains("official website")) {
            let pid = try await open("com.apple.Safari",url:URL(string:"https://www.apple.com/"),token:token)
            for _ in 0..<12 {
                try await Task.sleep(for:.milliseconds(400))
                let view = try await observe(pid,token)
                if view.nodes.contains(where:{
                    guard $0.element.string("AXRole") == "AXWebArea",
                          let url = $0.element.attribute("AXURL") as? URL else { return false }
                    return url.scheme == "https" && ["www.apple.com","apple.com"].contains(url.host ?? "") && $0.label.contains("Apple")
                }) { return agentText("В Safari открыт сайт Apple","Apple website open in Safari") }
            }
            throw ControlError.uncertain
        }
        if (command.contains("тёмн") || command.contains("темн") || command.contains("dark mode")) &&
            (command.contains("покажи") || command.contains("где") || command.contains("show")) {
            let pid = try await open("com.apple.systempreferences",url:URL(string:"x-apple.systempreferences:com.apple.Appearance-Settings.extension"),token:token)
            for _ in 0..<8 {
                try await Task.sleep(for:.milliseconds(320))
                let view = try await observe(pid,token)
                if let item = view.nodes.first(where:{
                    let label = $0.label.lowercased()
                    return ($0.rect != nil) && (label.contains("dark") || label.contains("тёмн") || label.contains("темная")) && !label.contains("menu")
                }), let frame = item.rect {
                    try await guide.mark(frame,kind:"highlight")
                    return agentText("Тёмное оформление","Dark appearance")
                }
            }
            throw ControlError.uncertain
        }
        if (command.hasPrefix("открой заметки и создай список покупок") || command.hasPrefix("open notes and create a shopping list")) {
            let title = command.hasPrefix("open") ? "Shopping list" : "Список покупок"
            let parts = intent.split(separator:":",maxSplits:1)
            let text = parts.count > 1 ? title + ":" + parts[1] : title
            guard await confirm(agentText("Создать заметку?","Create note?") + "\n" + text) else { throw CancellationError() }
            let pid = try await open("com.apple.Notes",token:token)
            try await Task.sleep(for:.milliseconds(480))
            _ = try await observe(pid,token)
            try key(45,pid,token,flags:.maskCommand)
            try await Task.sleep(for:.milliseconds(520))
            let app = AXUIElementCreateApplication(pid)
            try check(token,pid)
            guard let field = app.child("AXFocusedUIElement"), field.string("AXRole") == "AXTextArea",
                  let body = field.attribute("AXValue") as? String, body.isEmpty else { throw ControlError.stale }
            try await insert(text,pid,token,focus:field)
            try await Task.sleep(for:.milliseconds(200))
            try check(token,pid)
            guard field.string("AXValue").contains(text) else { throw ControlError.uncertain }
            return agentText("Заметка создана","Note created")
        }
        return nil
    }
}
