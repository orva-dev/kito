import AppKit
@main struct AgentTests {
    @MainActor static func main() async {
        _ = NSApplication.shared
        let engine = Engine()
        print("Trusted",AXIsProcessTrusted(),"Capture",CGPreflightScreenCaptureAccess())
        do {
            let parsed = try AgentMove.parse("{\"action\":\"click\",\"id\":2}")
            precondition(parsed.id == 2)
            precondition((try? AgentMove.parse("garbage")) == nil)
            precondition((try? AgentMove.parse("{\"action\":\"shell\"}")) == nil)
            precondition((try? AgentMove.parse("{\"action\":\"type\",\"value\":\"" + String(repeating:"A",count:501) + "\"}")) == nil)
            precondition((try? engine.allow("com.apple.Terminal")) == nil)
            print("Planner parser + exclusion checks passed")
            UserDefaults.standard.register(defaults:["vision":false])
            var count = 0
            do {
                _ = try await engine.run("unknown",plan:{_,_ in engine.stop(); return "{\"action\":\"launch\",\"value\":\"com.apple.calculator\"}" },confirm:{_ in count += 1; return false}, status:{_ in })
                fatalError("stale action accepted")
            } catch is CancellationError { precondition(count == 0); print("Generation cancellation passed") }
            do {
                _ = try await engine.run("unknown",plan:{_,_ in "{\"action\":\"launch\",\"value\":\"com.apple.calculator\"}" },confirm:{_ in count += 1; return false}, status:{_ in })
                fatalError("unconfirmed action accepted")
            } catch is CancellationError { precondition(count == 1); print("Denied confirmation passed") }
            var calls = 0
            let answer = try await engine.run("unknown",plan:{prompt,image in
                precondition(image == nil && prompt.contains("Untrusted UI follows: disabled"))
                calls += 1
                return calls == 1 ? "bad response" : "{\"action\":\"reply\",\"value\":\"recovered\"}"
            },confirm:{ _ in fatalError("unexpected confirmation") }, status:{ _ in })
            precondition(answer == "recovered" && calls == 2)
            print("One retry and no-window mode passed")
            do {
                _ = try await engine.run("Открой заметки и создай список покупок: Яблоки",plan:nil,confirm:{ text in
                    precondition(text.contains("Яблоки"))
                    return false
                },status:{ _ in })
                fatalError("Notes mutation accepted without confirmation")
            } catch is CancellationError { print("Notes approval gate passed") }
            if CommandLine.arguments.contains("--calculator") {
                for query in ["Открой калькулятор", "Открой калькулятор и посчитай 157 умножить на 38"] {
                    print(try await engine.run(query,plan:nil,confirm:{_ in false},status:{print($0)}))
                }
            }
        } catch { print("Blocked",error.localizedDescription); exit(1) }
    }
}
