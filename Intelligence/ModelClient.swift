import Foundation
import Security

enum Provider: String, CaseIterable, Sendable {
    case local, chatGPT, ollama, studio, compatible, gemini, live, openAI, realtime

    var title: String {
        switch self {
        case .chatGPT: return UserDefaults.standard.bool(forKey:"english") ? "ChatGPT subscription" : "Подписка ChatGPT"
        case .local: return UserDefaults.standard.bool(forKey: "english") ? "Built-in commands" : "Встроенные команды"
        case .ollama: return "Ollama"
        case .studio: return "LM Studio"
        case .compatible: return "OpenAI-compatible / MLX"
        case .gemini: return "Gemini"
        case .live: return "Gemini Live"
        case .openAI: return "OpenAI Responses"
        case .realtime: return "OpenAI Realtime"
        }
    }

    var defaultURL: String {
        switch self {
        case .local, .chatGPT: return ""
        case .ollama: return "http://127.0.0.1:11434"
        case .studio: return "http://127.0.0.1:1234"
        case .compatible: return "http://127.0.0.1:8080/v1"
        case .gemini, .live: return "https://generativelanguage.googleapis.com/v1beta"
        case .openAI, .realtime: return "https://api.openai.com/v1"
        }
    }

    var google: Bool { self == .gemini || self == .live }
    var pinned: Bool { google || self == .openAI || self == .realtime }
}

typealias ModelJSON = [String: Any]

struct ProviderFailure: LocalizedError {
    let errorDescription: String?
    init(_ ru: String, _ en: String) {
        errorDescription = UserDefaults.standard.bool(forKey: "english") ? en : ru
    }
    static var invalid: Self {
        Self("Ответ неполный. Проверь модель и формат API.", "Incomplete reply. Check model and API format.")
    }
    static var missing: Self {
        Self("Выбери модель из списка сервера.", "Select an available model from the server.")
    }
    static var vision: Self {
        Self("Проверь поддержку изображений и проектор модели или отключи снимки.",
             "Check vision support and model projector, or disable screenshots.")
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct ModelClient: Sendable {
    let provider: Provider
    let endpoint: String
    let model: String

    init(provider: Provider, endpoint: String, model: String) {
        self.provider = provider
        let input = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        var base = provider.pinned || input.isEmpty ? provider.defaultURL : input
        while base.hasSuffix("/") { base.removeLast() }
        if provider == .studio && base.hasSuffix("/v1") { base.removeLast(3) }
        if provider == .ollama && base.hasSuffix("/api") { base.removeLast(4) }
        self.endpoint = base
        let id = model.trimmingCharacters(in: .whitespacesAndNewlines)
        self.model = provider.google && id.hasPrefix("models/") ? String(id.dropFirst(7)) : id
    }

    static let transport: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        #if PROVIDER_TESTS
        config.protocolClasses = [ModelFixture.self]
        #endif
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 90
        config.httpMaximumConnectionsPerHost = 2
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }()

    private func baseURL() throws -> URL {
        let error = ProviderFailure("Укажи адрес HTTPS или локальный сервер на 127.0.0.1 без ключей и параметров.",
                                    "Use HTTPS or a local server at 127.0.0.1 without credentials or query parameters.")
        guard provider != .local, let url = URL(string: endpoint, encodingInvalidCharacters: false),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else { throw error }
        let loopback = ["127.0.0.1", "localhost", "[::1]", "::1"].contains(host.lowercased())
        if provider == .ollama || provider == .studio {
            guard loopback, url.path.isEmpty else { throw error }
        }
        guard url.scheme == "https" || (url.scheme == "http" && loopback) else { throw error }
        return url
    }

    // Credentials are scoped to a validated base URL. Never reuse a secret across custom endpoints.
    private func keyQuery() throws -> ModelJSON {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: provider.pinned ? "dev.orva.kito.models" : "dev.orva.kito.models." + provider.rawValue,
         kSecAttrAccount as String: try baseURL().absoluteString]
    }

    private func key() throws -> String {
        var query = try keyQuery()
        query[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &value)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = value as? Data,
              let secret = String(data: data, encoding: .utf8) else { throw keyError(status) }
        return secret
    }

    private func keyError(_ code: OSStatus) -> ProviderFailure {
        ProviderFailure("Связка ключей недоступна (\(code)). Проверь разрешение Kito.",
                        "Keychain error (\(code)). Check access for Kito.")
    }

    var hasKey: Bool { (try? key().isEmpty) == false }

    func saveKey(_ key: String) throws {
        var query = try keyQuery()
        let secret = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if secret.isEmpty {
            let result = SecItemDelete(query as CFDictionary)
            guard result == errSecSuccess || result == errSecItemNotFound else { throw keyError(result) }
            return
        }
        guard secret.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw ProviderFailure("Убери пробелы и переносы из ключа.", "Remove whitespace from the key.")
        }
        let fields: ModelJSON = [kSecValueData as String: Data(secret.utf8),
                                 kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var result = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if result == errSecItemNotFound {
            query.merge(fields) { _, value in value }
            result = SecItemAdd(query as CFDictionary, nil)
        }
        guard result == errSecSuccess else { throw keyError(result) }
    }

    func request(_ path: String, query: [URLQueryItem] = []) throws -> URLRequest {
        var url = try baseURL().appendingPathComponent(path)
        if !query.isEmpty { url.append(queryItems: query) }
        var req = URLRequest(url: url)
        #if PROVIDER_TESTS
        let token = "fixture"
        #else
        let token = try key()
        #endif
        if provider.pinned && token.isEmpty {
            throw ProviderFailure("Сохрани ключ API в настройках моделей.", "Save your API key in Models.")
        }
        if !token.isEmpty {
            if provider.google { req.setValue(token, forHTTPHeaderField: "x-goog-api-key") }
            else { req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        }
        return req
    }

    private func call(_ path: String, _ body: ModelJSON? = nil,
                      query: [URLQueryItem] = [], vision: Bool = false) async throws -> ModelJSON {
        try Task.checkCancellation()
        var req = try request(path, query: query)
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        } else { req.timeoutInterval = 12 }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await Self.transport.data(for: req) }
        catch {
            try Task.checkCancellation()
            throw ProviderFailure("Нет ответа от \(provider.title). Проверь подключение, адрес и запуск сервера.",
                                  "No response from \(provider.title). Check network, address and server status.")
        }
        try Task.checkCancellation()
        switch (response as? HTTPURLResponse)?.statusCode ?? 0 {
        case 200...299: break
        case 401, 403: throw ProviderFailure("Проверь ключ API и доступ к модели.", "Check your API key and model access.")
        case 404: throw ProviderFailure("Проверь адрес API и имя установленной модели.", "Check the API base URL and installed model ID.")
        case 429: throw ProviderFailure("Проверь квоту API или повтори позже.", "Check API quota or retry later.")
        case let status where vision && [400, 422, 500].contains(status): throw ProviderFailure.vision
        case let code: throw ProviderFailure("Ошибка HTTP \(code). Проверь адрес и модель.", "HTTP \(code). Check URL and model.")
        }
        guard data.count <= 16_777_216, let json = try? JSONSerialization.jsonObject(with: data) as? ModelJSON else {
            throw ProviderFailure.invalid
        }
        return json
    }

    private func googleModels() async throws -> [ModelJSON] {
        var entries: [ModelJSON] = []
        var cursor: String?
        for _ in 0..<8 {
            var parameters = [URLQueryItem(name: "pageSize", value: "100")]
            if let cursor { parameters.append(URLQueryItem(name: "pageToken", value: cursor)) }
            let page = try await call("models", query: parameters)
            guard let rows = page["models"] as? [ModelJSON] else { throw ProviderFailure.invalid }
            entries += rows.filter { info in
                guard let modes = info["supportedGenerationMethods"] as? [String] else { return false }
                return modes.contains(provider == .live ? "bidiGenerateContent" : "generateContent")
            }
            cursor = page["nextPageToken"] as? String
            if cursor?.isEmpty != false { break }
        }
        return entries
    }

    private func isLocalModel(_ info: ModelJSON) -> Bool {
        let name = (info["name"] as? String ?? model).lowercased()
        return !name.hasSuffix(":cloud") && !name.hasSuffix("-cloud")
            && !name.hasSuffix(":remote") && !name.hasSuffix("-remote")
            && (info["remote_host"] as? String ?? "").isEmpty
            && (info["remote_model"] as? String ?? "").isEmpty
    }

    func test() async throws -> [String] {
        let names: [String]
        switch provider {
        case .local: return []
        case .chatGPT: try await ChatGPT.requireLogin(); return []
        case .gemini, .live:
            names = try await googleModels().compactMap { item in
                guard let id = item["name"] as? String, id.hasPrefix("models/") else { return nil }
                return String(id.dropFirst(7))
            }
        case .ollama:
            let tags = try await call("api/tags")
            guard let rows = tags["models"] as? [ModelJSON] else { throw ProviderFailure.invalid }
            names = rows.filter(isLocalModel).compactMap { $0["name"] as? String }
        case .studio, .compatible, .openAI, .realtime:
            let list = try await call(provider == .studio ? "v1/models" : "models")
            guard let rows = list["data"] as? [ModelJSON] else { throw ProviderFailure.invalid }
            names = rows.compactMap { $0["id"] as? String }
        }
        guard !names.isEmpty else {
            throw ProviderFailure("Сервер ответил, но доступных моделей нет. Проверь загрузку модели и права API.",
                                  "Server online, no models available. Check loaded models and API access.")
        }
        if !model.isEmpty && names.contains(model) && (provider == .live || provider == .realtime) {
            _ = try await socketTurn(nil, image: nil)
        }
        return Set(names).sorted()
    }

    private struct Metadata {
        var vision: Bool?
        var tools: Bool?
        var context: Int?
        var format: String?
    }

    private func metadata() async throws -> Metadata {
        guard !model.isEmpty else { throw ProviderFailure.missing }
        switch provider {
        case .ollama:
            guard isLocalModel([:]) else { throw ProviderFailure.missing }
            let entry = try await call("api/show", ["model": model])
            guard isLocalModel(entry) else { throw ProviderFailure.missing }
            let caps = entry["capabilities"] as? [String]
            let info = entry["model_info"] as? ModelJSON
            let limit = info?.first { $0.key.hasSuffix(".context_length") }?.value as? Int
            let details = entry["details"] as? ModelJSON
            return Metadata(vision: caps?.contains("vision"), tools: caps?.contains("tools"),
                            context: limit, format: details?["format"] as? String)
        case .studio:
            let response = try await call("api/v1/models")
            let models = response["models"] as? [ModelJSON] ?? []
            guard let entry = models.first(where: {
                ($0["key"] as? String) == model || (($0["loaded_instances"] as? [ModelJSON]) ?? [])
                    .contains(where: { ($0["id"] as? String) == model })
            }) else { throw ProviderFailure.missing }
            let caps = entry["capabilities"] as? ModelJSON
            return Metadata(vision: caps?["vision"] as? Bool, tools: caps?["trained_for_tool_use"] as? Bool,
                            context: entry["max_context_length"] as? Int, format: entry["format"] as? String)
        case .gemini, .live:
            guard let info = try await googleModels().first(where: { ($0["name"] as? String) == "models/" + model })
            else { throw ProviderFailure.missing }
            return Metadata(context: info["inputTokenLimit"] as? Int)
        default: return Metadata()
        }
    }

    func capabilities() async throws -> String {
        guard provider != .openAI && provider != .realtime && provider != .compatible else { return "" }
        let info = try await metadata()
        let en = UserDefaults.standard.bool(forKey: "english")
        func flag(_ b: Bool?) -> String {
            guard let b else { return "?" }
            return b ? (en ? "yes" : "да") : (en ? "no" : "нет")
        }
        let context = info.context.map(String.init) ?? "?"
        if provider.google { return (en ? "Max input " : "Макс. ввод ") + context }
        let suffix = info.format.map { " · " + $0.uppercased() } ?? ""
        return (en ? "Vision \(flag(info.vision)) · Tools \(flag(info.tools)) · Max context \(context)"
                   : "Изображения \(flag(info.vision)) · Инструменты \(flag(info.tools)) · Макс. контекст \(context)") + suffix
    }

    func ask(_ prompt: String, image: Data?) async throws -> String {
        guard provider != .local, provider == .chatGPT || !model.isEmpty else { throw ProviderFailure.missing }
        if provider.google {
            guard model.range(of: "^[A-Za-z0-9_][A-Za-z0-9_.-]*$", options: .regularExpression) != nil else {
                throw ProviderFailure.missing
            }
        }
        let jpeg = image?.base64EncodedString()
        let result: String?
        switch provider {
        case .chatGPT: return try await ChatGPT.ask(prompt,image:image,model:model)
        case .local: throw ProviderFailure.missing
        case .live, .realtime:
            result = try await socketTurn(prompt, image: image)
        case .gemini:
            var parts: [ModelJSON] = [["text": prompt]]
            if let jpeg { parts.append(["inlineData": ["mimeType": "image/jpeg", "data": jpeg]]) }
            let response = try await call("models/\(model):generateContent",
                                          ["contents": [["role": "user", "parts": parts]]], vision: image != nil)
            let first = (response["candidates"] as? [ModelJSON])?.first
            guard first?["finishReason"] as? String == "STOP" else { throw ProviderFailure.invalid }
            let content = first?["content"] as? ModelJSON
            result = (content?["parts"] as? [ModelJSON])?.filter { $0["thought"] as? Bool != true }
                .compactMap { $0["text"] as? String }.joined()
        case .openAI:
            let input: ModelJSON = ["role": "user", "content": Self.openAIContent(prompt, image: image)]
            let response = try await call("responses", ["model": model, "store": false,
                                                       "input": [input]], vision: image != nil)
            result = try Self.outputText(response)
        case .ollama:
            let meta = try await metadata()
            if image != nil && meta.vision == false { throw ProviderFailure.vision }
            var message: ModelJSON = ["role": "user", "content": prompt]
            if let jpeg { message["images"] = [jpeg] }
            let response = try await call("api/chat", ["model": model, "stream": false, "messages": [message]],
                                          vision: image != nil)
            guard response["done"] as? Bool == true, response["done_reason"] as? String != "length" else {
                throw ProviderFailure.invalid
            }
            result = (response["message"] as? ModelJSON)?["content"] as? String
        case .studio, .compatible:
            var message: ModelJSON = ["role": "user", "content": prompt]
            if let jpeg {
                if provider == .studio {
                    let meta = try? await metadata()
                    if meta?.vision == false { throw ProviderFailure.vision }
                }
                let parts: [ModelJSON] = [["type": "text", "text": prompt],
                                         ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + jpeg]]]
                message["content"] = parts
            }
            let path = provider == .studio ? "v1/chat/completions" : "chat/completions"
            let response = try await call(path, ["model": model, "messages": [message],
                                                 "stream": false], vision: image != nil)
            let choice = (response["choices"] as? [ModelJSON])?.first
            if let reason = choice?["finish_reason"] as? String, reason != "stop" { throw ProviderFailure.invalid }
            result = (choice?["message"] as? ModelJSON)?["content"] as? String
        }
        try Task.checkCancellation()
        guard let output = result?.trimmingCharacters(in: .whitespacesAndNewlines),
              !output.isEmpty, output.utf8.count <= 65536 else { throw ProviderFailure.invalid }
        return output
    }

    static func openAIContent(_ text: String, image: Data?) -> [ModelJSON] {
        var items: [ModelJSON] = [["type": "input_text", "text": text]]
        if let image {
            items.append(["type": "input_image", "image_url": "data:image/jpeg;base64," + image.base64EncodedString()])
        }
        return items
    }

    static func outputText(_ response: ModelJSON) throws -> String {
        guard response["status"] as? String == "completed", let items = response["output"] as? [ModelJSON] else {
            throw ProviderFailure.invalid
        }
        return items.filter { $0["type"] as? String == "message" && $0["role"] as? String == "assistant" }
            .flatMap { $0["content"] as? [ModelJSON] ?? [] }
            .filter { $0["type"] as? String == "output_text" }.compactMap { $0["text"] as? String }.joined()
    }
}
