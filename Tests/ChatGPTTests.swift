import Foundation
@main enum ChatGPTTests {
    static func main() async throws {
        precondition(ChatGPT.route("Сколько будет 2 + 2?",choice:"auto",context:false) == "gpt-6-luna")
        precondition(ChatGPT.route("Нажми на кнопку",choice:"auto",context:false) == "gpt-6.1-terra")
        precondition(ChatGPT.route("hello",choice:"auto",context:true) == "gpt-6.1-terra")
        precondition(ChatGPT.route("hello",choice:"default",context:true) == "")
        precondition(ChatGPT.route("hello",choice:"gpt-6-luna",context:true) == "gpt-6-luna")
        print("Model routing PASS")
        precondition(ChatGPT.parse("Logged in using ChatGPT",code:0) == .connected)
        precondition(ChatGPT.parse("Not logged in",code:1) == .signedOut)
        precondition(ChatGPT.parse("Logged in using an API key",code:0) == .other)
        precondition(ChatGPT.parse("Logged in using ChatGPT",code:1) == .other)
        precondition(ChatGPT.parse("Unrecognized",code:0) == .other)
        precondition(ChatGPT.arguments.contains("read-only") && ChatGPT.arguments.contains("forced_login_method=\"chatgpt\""))
        print("ChatGPT status parsing and auth policy PASS")
        if CommandLine.arguments.contains("--status") {
            let client = ModelClient(provider:.chatGPT,endpoint:"",model:"")
            _ = try await client.test()
            print("ChatGPT sign-in via CLI PASS")
        }
    }
}
