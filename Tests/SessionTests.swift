import AppKit
@main struct SessionTests {
    @MainActor static func main() async {
        _ = NSApplication.shared
        let s = Session()
        s.submit("Открой заметки и создай список покупок: яблоки")
        for _ in 0..<100 where s.decision == nil {try? await Task.sleep(for:.milliseconds(5))}
        precondition(s.decision != nil && s.phase == .confirming)
        s.answer(false)
        await s.job?.value
        precondition(s.phase == .interrupted && s.decision == nil)
        print("Cancelled confirmation passed")
        s.job = Task { }
        for state in [Phase.thinking, .planning] {
            s.phase = state
            precondition(!s.interruptOnInput)
        }
        s.phase = .executing
        precondition(s.interruptOnInput)
        s.cancel(all:true)
        precondition(!s.interruptOnInput)
        print("Input during model wait and action interruption passed")
        var samples = [Double]()
        for _ in 0..<100 {
            let old = s.ticket.id
            let t = ProcessInfo.processInfo.systemUptime
            s.cancel(all:true)
            samples.append((ProcessInfo.processInfo.systemUptime-t)*1000)
            precondition(!s.ticket.accepts(old))
        }
        samples.sort()
        print("Idle cancellation ms median",samples[50],"p95",samples[94])
        s.submit("Открой заметки и создай список покупок: яблоки")
        for _ in 0..<100 where s.decision == nil {try? await Task.sleep(for:.milliseconds(5))}
        let pending = s.job
        s.cancel(all:true)
        s.answer(true)
        await pending?.value
        precondition(s.decision == nil && s.job == nil && s.phase == .interrupted)
        print("Stale approval rejected")
    }
}
