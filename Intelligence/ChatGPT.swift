import Foundation

/// Use the supported CLI boundary. Never parse auth.json, request tokens or pass an API key.
enum ChatGPT {
    static var binary: URL? {
        let paths = ["/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
                     "/Applications/Codex.app/Contents/Resources/codex",
                     "/opt/homebrew/bin/codex", "/usr/local/bin/codex",
                     NSHomeDirectory()+"/.local/bin/codex"]
        return paths.first { FileManager.default.isExecutableFile(atPath:$0) }.map{URL(fileURLWithPath:$0)}
    }
    enum Login:Equatable { case connected, signedOut, other }
    static func parse(_ text:String, code:Int32)->Login {
        let lines = text.split(whereSeparator: { $0.isNewline }).map{$0.trimmingCharacters(in:.whitespaces)}
        if code == 0 && lines.contains(where:{$0.hasPrefix("Logged in using ChatGPT")}) {return .connected}
        if lines.contains(where:{$0.hasPrefix("Not logged in")}) {return .signedOut}
        return .other
    }
    static let missing = ProviderFailure("Установи или обнови приложение ChatGPT либо Codex CLI.","Install or update the ChatGPT app or Codex CLI.")
    static let signIn = ProviderFailure("Войди в ChatGPT в настройках моделей Kito.","Sign in to ChatGPT in Kito’s model settings.")
    static let conflict = ProviderFailure("Не удалось подтвердить вход через ChatGPT. Проверь способ входа в Codex. Ключ API не используется.","Could not verify ChatGPT sign-in. Check Codex authentication. API keys are not used.")
    static func status() async throws -> Login {
        let r = try await run(["login","status"],timeout:12)
        return parse(r.out+"\n"+r.err,code:r.code)
    }
    static func requireLogin() async throws {
        switch try await status() {
        case .connected: return
        case .signedOut: throw signIn
        case .other: throw conflict
        }
    }
    static func login() async throws {
        switch try await status() {
        case .connected:return
        case .other:throw conflict
        case .signedOut:break
        }
        let r = try await run(["login"],timeout:240)
        guard r.code == 0 else {throw signIn}
        try await requireLogin()
    }
    static let arguments = ["exec","--ignore-user-config","--skip-git-repo-check","--ephemeral",
        "--sandbox","read-only","--web-search","disabled","--no-subagents","--no-read-memories",
        "--disable","apps","--disable","plugins","--disable","hooks","--disable","shell_tool",
        "--disable","unified_exec","-c","forced_login_method=\"chatgpt\"","-c","approval_policy=\"never\"","--color","never"]
    static func route(_ intent:String, choice:String, context:Bool) -> String {
        if ["gpt-6-luna","gpt-6.1-terra"].contains(choice) {return choice}
        guard choice == "auto" else {return ""}
        let verbs = ["нажм","клик","покаж","откро","откр","переключ","перейд","запуст","найди","экран","выдел","введи","созда","настро","закро","сохран","включ","выключ","обвед","прокрут","передвин","встав","окн","отправ","click","open ","show ","switch ","press ","find ","screen","highlight","scroll","type ","create ","send ","window","drag "]
        return context || verbs.contains(where:intent.lowercased().contains) ? "gpt-6.1-terra" : "gpt-6-luna"
    }
    static func ask(_ input:String,image:Data?,model:String = "") async throws -> String {
        try await requireLogin()
        let instruction = "Return one JSON object as requested, with no markdown. Do not use tools or access any files. Only propose a next step for Kito to review.\n"
        let selected = route("",choice:model,context:false)
        let options = selected.isEmpty ? arguments : arguments + ["--model",selected,"-c","model_reasoning_effort=\"low\""]
        let result: Result
        do {
            result = try await run(options,input:instruction+input,image:image,timeout:35)
        } catch let error as URLError where error.code == .timedOut {
            throw ProviderFailure("Нет ответа от ChatGPT за 35 секунд. Проверь подключение или выбери другую модель.", "ChatGPT did not reply within 35 seconds. Check the connection or select another model.")
        }
        try Task.checkCancellation()
        guard result.code == 0, !result.out.isEmpty else {
            let error = result.err.lowercased()
            if error.contains("usage limit") || error.contains("quota") || error.contains("rate limit") {
                throw ProviderFailure("Достигнут лимит Codex. Проверь использование в ChatGPT и повтори позже.","Codex limit reached. Check ChatGPT usage and retry later.")
            }
            if error.contains("unexpected argument") || error.contains("unknown feature") {throw missing}
            throw ProviderFailure("Codex не ответил. Проверь интернет, вход в ChatGPT и доступные лимиты.","Codex did not respond. Check connectivity, ChatGPT sign-in and usage limits.")
        }
        return result.out
    }

    struct Result { let code:Int32; let out:String; let err:String }
    private final class Buffer: @unchecked Sendable {
        let lock = NSLock()
        private var bytes = Data()
        func append(_ data:Data) {
            lock.lock(); defer {lock.unlock()}
            bytes.append(data)
            if bytes.count > 65536 {bytes = Data(bytes.suffix(65536))}
        }
        var text:String {
            lock.lock(); defer {lock.unlock()}
            return String(decoding:bytes,as:UTF8.self).trimmingCharacters(in:.whitespacesAndNewlines)
        }
    }
    private static func run(_ args:[String], input:String? = nil, image:Data? = nil, timeout:Double) async throws -> Result {
        guard let tool = binary else {throw missing}
        try Task.checkCancellation()
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("Kito-"+UUID().uuidString,isDirectory:true)
        try fm.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        defer {try? fm.removeItem(at:dir)}
        let process = Process()
        process.currentDirectoryURL = dir
        process.executableURL = tool
        process.environment = ["HOME":NSHomeDirectory(),"TMPDIR":NSTemporaryDirectory(),
            "PATH":"/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin","LANG":"en_US.UTF-8","NO_COLOR":"1"]
        var options = args
        if let image {
            let url = dir.appendingPathComponent("window.jpg")
            try image.write(to:url,options:.withoutOverwriting)
            options += ["--image",url.path]
        }
        if input != nil {options.append("-")}
        process.arguments = options
        let output = Pipe(), errors = Pipe(), stdin = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = stdin
        let out = Buffer(), err = Buffer()
        try process.run()
        let group = DispatchGroup()
        for (pipe,buffer) in [(output,out),(errors,err)] {
            DispatchQueue.global(qos:.utility).async(group:group){
                let h = pipe.fileHandleForReading
                while let chunk = try? h.read(upToCount:8192), !chunk.isEmpty {buffer.append(chunk)}
            }
        }
        DispatchQueue.global(qos:.utility).async {
            let h = stdin.fileHandleForWriting
            defer {try? h.close()}
            if let input {try? h.write(contentsOf:Data(input.utf8))}
        }
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        do {
            while process.isRunning {
                if ProcessInfo.processInfo.systemUptime > deadline {throw URLError(.timedOut)}
                try await Task.sleep(for:.milliseconds(40))
            }
            try Task.checkCancellation()
        } catch {
            if process.isRunning {process.terminate()}
            throw error
        }
        let drained: Bool = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos:.utility).async {
                continuation.resume(returning:group.wait(timeout:.now()+2) == .success)
            }
        }
        try Task.checkCancellation()
        guard drained else {throw URLError(.cannotDecodeRawData)}
        return Result(code:process.terminationStatus,out:out.text,err:err.text)
    }
}
