import SwiftUI
import Combine
typealias Stored<T> = SwiftUI.State<T>
let prefs = UserDefaults.standard
func tr(_ ru:String,_ en:String) -> String { prefs.bool(forKey:"english") ? en : ru }

struct Ticket {
    private(set) var id = UUID()
    mutating func renew() -> UUID { id = UUID(); return id }
    func accepts(_ candidate: UUID) -> Bool { candidate == id }
}
@MainActor final class Session: ObservableObject {
    let voice = Voice()
    let engine = Engine()
    @Published var phase = Phase.idle
    @Published var expanded = true
    @Published var message = ""
    @Published var draft = ""
    @Published var visible = true
    @Published var focusRequest = UUID()
    @Published var shortcutIssue = ""
    @Published var latency: Double?
    @Published var elapsed: Double?
    var job: Task<Void,Never>?
    // Pointer movement is only a stop signal while controlling the Mac.
    var interruptOnInput: Bool {
        job != nil && decision == nil && phase != .planning && phase != .thinking
    }
    var ticket = Ticket()
    var decision: CheckedContinuation<Bool,Never>?
    var reveal: ()->Void = {}
    var sleepPanel: ()->Void = {}
    var wakeTimer: Task<Void,Never>?
    var minimize: ()->Void = {}
    var openSettings: ()->Void = {}
    var resize: ()->Void = {}
    var shortcutChanged: ()->Void = {}
    var lastIntent = ""
    private var observers = Set<AnyCancellable>()
    init() {
        voice.onFinal = { [weak self] words in
            guard let self, self.decision == nil else { return }
            if prefs.bool(forKey:"wakeOnly") {
                guard let command = KitoUtterance.addressed(words), !command.isEmpty else {return}
                let hidden = !self.visible
                if hidden { self.reveal() }
                self.submit(command)
                if hidden {self.returnToStandby()}
            } else {
                if !prefs.bool(forKey:"continuous") { self.voice.stop() }
                self.submit(words)
            }
        }
        voice.onInterrupt = { [weak self] in self?.cancel() }
        voice.onError = { [weak self] issue in
            self?.cancel()
            if self?.visible == false {self?.reveal()}
            self?.report(issue,.error)
        }
        voice.$partial.sink { [weak self] words in
            guard let self, self.job == nil, self.voice.active else {return}
            self.phase = words.isEmpty ? .listening : .voiceDetected
        }.store(in:&observers)
        voice.$active.sink { [weak self] on in
            guard let self, self.job == nil else {return}
            self.phase = on ? .listening : .idle
        }.store(in:&observers)
    }
    func returnToStandby() {
        let id = ticket.id
        wakeTimer?.cancel()
        wakeTimer = Task { [weak self] in
            guard let self else {return}
            await job?.value
            while voice.speaking && !Task.isCancelled {try? await Task.sleep(for:.milliseconds(300))}
            try? await Task.sleep(for:.seconds(6))
            guard !Task.isCancelled, ticket.accepts(id), draft.isEmpty, decision == nil,
                  voice.active, prefs.bool(forKey:"wakeOnly") else {return}
            sleepPanel()
        }
    }
    func setExpanded(_ value:Bool, focus:Bool=false) {
        expanded = value
        resize()
        if focus {focusRequest = UUID()}
    }
    func microphone() {
        if voice.active || voice.starting { voice.stop(); return }
        if job == nil { message = "" }
        voice.start()
    }
    func switchMode() {
        if voice.active || voice.starting { voice.stop(); setExpanded(true,focus:true) }
        else { microphone(); if job == nil {setExpanded(false)} }
    }
    func report(_ text:String, _ state:Phase) {
        phase = state
        message = text
        if !text.isEmpty && !expanded {expanded = true}
        resize()
    }
    func answer(_ allowed:Bool) {
        guard let response = decision else { return }
        decision = nil
        report("",.executing)
        response.resume(returning:allowed)
    }
    func cancel(all:Bool=false) {
        wakeTimer?.cancel()
        _ = ticket.renew()
        job?.cancel()
        job = nil
        answer(false)
        engine.stop()
        voice.silence()
        if all { voice.stop() }
        report("",.interrupted)
    }
    func submit(_ raw:String) {
        let intent = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !intent.isEmpty else {return}
        let word = intent.lowercased().trimmingCharacters(in:.punctuationCharacters)
        if ["стоп","стой","отмена","stop","cancel","нет, не туда","стой, не туда","подожди","pause"].contains(word) {
            cancel()
            if ["подожди","pause"].contains(word) {phase = .paused}
            return
        }
        if ["продолжай","resume"].contains(word), !lastIntent.isEmpty {
            draft = lastIntent
            setExpanded(true,focus:true)
            report(tr("Проверь команду перед повтором","Review before retrying"),.waitingForUser)
            return
        }
        cancel()
        lastIntent = intent
        draft = ""
        report("",.thinking)
        let id = ticket.renew()
        let provider = Provider(rawValue:prefs.string(forKey:"provider") ?? "") ?? .local
        let chosen = prefs.string(forKey:"chatRoute") ?? "auto"
        let model = provider == .chatGPT ? ChatGPT.route(intent, choice:chosen, context:prefs.bool(forKey:"vision")) : prefs.string(forKey:"model") ?? ""
        let client = ModelClient(provider:provider,endpoint:prefs.string(forKey:"endpoint") ?? provider.defaultURL, model:model)
        let custom = prefs.string(forKey:"instructions") ?? ""
        let start = ProcessInfo.processInfo.systemUptime
        job = Task { [self] in
            defer {if ticket.accepts(id) {job = nil}}
            let planner: (String, Data?) async throws -> String = { [self] prompt, image in
                try Task.checkCancellation()
                guard ticket.accepts(id) else {throw CancellationError()}
                let label = model == "gpt-6.1-terra" ? "Terra" : model == "gpt-6-luna" ? "Luna" : "ChatGPT"
                report(provider == .chatGPT ? tr("Жду ответ от ","Waiting for ") + label + "…" : tr("Жду ответ…","Waiting for a reply…"), .planning)
                defer { if ticket.accepts(id) { phase = .executing } }
                let t = ProcessInfo.processInfo.systemUptime
                let result = try await client.ask(prompt+"\nUser preferences: "+custom,image:image)
                try Task.checkCancellation()
                guard ticket.accepts(id) else {throw CancellationError()}
                latency = (ProcessInfo.processInfo.systemUptime-t)*1000
                return result
            }
            do {
                try Task.checkCancellation()
                let result = try await engine.run(intent, plan:provider == .local ? nil : planner, confirm:{ [self] text in
                    guard ticket.accepts(id), !Task.isCancelled else {return false}
                    return await withCheckedContinuation { callback in
                        decision = callback
                        report(text,.confirming)
                    }
                }, status:{ [self] text in
                    guard ticket.accepts(id) else {return}
                    report(text,.executing)
                })
                guard ticket.accepts(id), !Task.isCancelled else {return}
                elapsed = (ProcessInfo.processInfo.systemUptime-start)*1000
                report(result,.completed)
                if prefs.bool(forKey:"speak") {voice.speak(result)}
            } catch {
                guard ticket.accepts(id) else {return}
                if error is CancellationError {
                    report(tr("Отменено","Cancelled"),.interrupted)
                } else {report(error.localizedDescription,error is URLError ? .disconnected : .error)}
            }
        }
    }
}
