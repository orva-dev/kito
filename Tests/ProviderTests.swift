import Foundation

#if PROVIDER_TESTS
  // Intercept every request before DNS resolution. All model names and responses in this file
  // are test fixtures. No live provider, model runtime, key or screen is used.
  final class ModelFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
      let url = request.url!
      let path = url.path
      precondition(
        request.value(
          forHTTPHeaderField: url.host == "generativelanguage.googleapis.com"
            ? "x-goog-api-key" : "Authorization") != nil)
      let post = request.httpMethod == "POST"
      var body = ""
      if let stream = request.httpBodyStream {
        stream.open()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
          let size = stream.read(&buffer, maxLength: buffer.count)
          guard size > 0 else { break }
          body += String(decoding: buffer.prefix(size), as: UTF8.self)
        }
        stream.close()
      } else if let data = request.httpBody {
        body = String(decoding: data, as: UTF8.self)
      }
      var object: ModelJSON
      if post && path != "/api/show" {
        precondition(
          body.contains("test_prompt") && body.contains("YWJj"),
          "Missing image or prompt " + path + " " + body)
      }
      switch path {
      case "/api/tags":
        object = [
          "models": [
            ["name": "test"], ["name": "other:cloud"],
            ["name": "cloud", "remote_host": "example.invalid"],
          ]
        ]
      case "/api/show":
        object = [
          "capabilities": body.contains("text-only") ? ["tools"] : ["vision", "tools"],
          "model_info": ["test.context_length": 4096],
        ]
      case "/api/chat": object = ["done": true, "message": ["content": "yes"]]
      case "/api/v1/models":
        object = [
          "models": [
            [
              "key": "test", "capabilities": ["vision": true, "trained_for_tool_use": true],
              "max_context_length": 8192,
            ]
          ]
        ]
      case "/v1/models": object = ["data": [["id": "test"]]]
      case "/v1/chat/completions":
        object = ["choices": [["finish_reason": "stop", "message": ["content": "yes"]]]]
      case "/v1/responses":
        precondition(body.contains("\"store\":false"))
        object = [
          "status": "completed",
          "output": [
            [
              "type": "message", "role": "assistant",
              "content": [["type": "output_text", "text": "yes"]],
            ]
          ],
        ]
      case "/v1beta/models":
        object = [
          "models": [
            ["name": "models/test", "supportedGenerationMethods": ["generateContent"]],
            ["name": "models/embed", "supportedGenerationMethods": ["embedContent"]],
          ]
        ]
      case "/v1beta/models/test:generateContent":
        object = [
          "candidates": [
            [
              "finishReason": "STOP",
              "content": ["parts": [["thought": true, "text": "no"], ["text": "yes"]]],
            ]
          ]
        ]
      default: fatalError("Unexpected request " + path)
      }
      let data = try! JSONSerialization.data(withJSONObject: object)
      client?.urlProtocol(
        self,
        didReceive: HTTPURLResponse(
          url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!,
        cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: data)
      client?.urlProtocolDidFinishLoading(self)
    }
  }
  @main enum ModelTest {
    static func main() async throws {
      for item: Provider in [.ollama, .studio, .compatible, .openAI, .gemini] {
        let api = ModelClient(provider: item, endpoint: "", model: "test")
        let list = try await api.test()
        precondition(list == ["test"])
        let text = try await api.ask("test_prompt", image: Data("abc".utf8))
        precondition(text == "yes")
        print(item, "PASS")
      }
      for pair: (Provider, String) in [
        (.ollama, "https://external.invalid"), (.studio, "http://localhost.evil.invalid"),
        (.compatible, "https://api.invalid/v1?key=no"),
        (.compatible, "http://user:password@127.0.0.1:8080/v1"),
        (.compatible, "http://external.invalid/v1"),
      ] {
        do {
          _ = try ModelClient(provider: pair.0, endpoint: pair.1, model: "test").request("models")
          fatalError("Unexpected allow")
        } catch is ProviderFailure {}
      }
      print("Endpoint restrictions PASS")
      let google = ModelClient(
        provider: .gemini, endpoint: "https://external.invalid", model: "models/test")
      precondition(google.model == "test" && google.endpoint == Provider.gemini.defaultURL)
      for provider: Provider in [.ollama, .studio] {
        let capabilities = try await ModelClient(provider: provider, endpoint: "", model: "test")
          .capabilities()
        precondition(capabilities.contains(provider == .ollama ? "4096" : "8192"))
      }
      for model in ["text-only", "test:cloud"] {
        do {
          _ = try await ModelClient(provider: .ollama, endpoint: "", model: model).ask(
            "test_prompt", image: Data("abc".utf8))
          fatalError("Unsupported model accepted")
        } catch is ProviderFailure {}
      }
      do {
        _ = try ModelClient.outputText(["status": "incomplete", "output": []])
        fatalError("Incomplete status accepted")
      } catch is ProviderFailure {}
      print("Metadata, unsupported models and incomplete status PASS")
    }
  }
#endif
