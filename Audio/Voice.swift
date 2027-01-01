import Accelerate
import AVFoundation
import Combine
import Speech
import Carbon

// The audio tap belongs to Core Audio, never to the main actor. Drop a buffer
// rather than wait on a request swap. The UI samples just the latest reading.
private final class MicStream: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var rms = 0.0

    func replace(with next: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock()
        let previous = request
        request = next
        lock.unlock()
        previous?.endAudio()
    }

    func sample() -> Double {
        lock.lock()
        defer { lock.unlock() }
        let value = rms
        rms = 0
        return value
    }

    func receive(_ buffer: AVAudioPCMBuffer, at time: AVAudioTime) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        var value: Float = 0
        vDSP_rmsqv(samples, vDSP_Stride(buffer.stride), &value, vDSP_Length(buffer.frameLength))
        guard lock.try() else { return }
        defer { lock.unlock() }
        rms = max(rms, Double(value))
        request?.append(buffer)
    }
}

enum KitoUtterance {
    static func normalize(_ text: String) -> String {
        text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    // Only the first word can wake Kito. Never forward unaddressed speech.
    static func addressed(_ text: String) -> String? {
        let pattern = #"(?i)^\s*(?:(?:эй|hey)[\s,!.:?-]+)?(?:кито|кита|kito)(?=$|[\s,.!?:-])[\s,.!?:-]*"#
        guard let range = text.range(of:pattern,options:.regularExpression) else {return nil}
        return String(text[range.upperBound...]).trimmingCharacters(in:.whitespacesAndNewlines)
    }

    static func interrupts(_ text: String) -> Bool {
        var words = normalize(text).split(separator: " ")
        while let word = words.first, ["кито","кита","kito","нет","no","please","пожалуйста","эй","hey"].contains(word) {
            words.removeFirst()
        }
        guard let first = words.first else { return false }
        return ["стой","стоп","подожди","отмена","остановись","прекрати","stop","wait","cancel","pause"].contains(first)
            || words.starts(with: ["не","туда"]) || words.starts(with: ["wrong","window"])
    }
}

@MainActor
final class Voice: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var starting = false
    @Published private(set) var active = false
    @Published private(set) var speaking = false
    @Published private(set) var partial = ""
    @Published private(set) var level = 0.0
    @Published private(set) var latencyMS: Double?
    var onFinal: (String) -> Void = { _ in }
    var onInterrupt: () -> Void = {}
    var onError: (String) -> Void = { _ in }

    private let defaults = UserDefaults.standard
    private let synth = AVSpeechSynthesizer()
    private var output: AVSpeechUtterance?
    private var echo = ""
    private var echoUntil = 0.0
    private var engine: AVAudioEngine?
    private let stream = MicStream()
    private var recognizer: SFSpeechRecognizer?
    private var job: SFSpeechRecognitionTask?
    private var route: NSObjectProtocol?
    private var timer: Task<Void, Never>?
    private var startup: Task<AVAudioEngine?, Error>?
    private var recovery: Task<Void, Never>?
    private var generation = 0
    private var turn = 0
    private var retryCount = 0
    private var requested = false
    private var microphone = ""
    private var language = ""
    private var started = 0.0
    private var lastSignal = 0.0
    private var receivedText = false
    private var lastText = 0.0
    private var finishing: Double?
    private var interrupted = false
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var english: Bool { defaults.bool(forKey: "english") }
    private var locale: String { english ? "en-US" : "ru-RU" }
    private var uid: String { defaults.string(forKey: "microphoneUID") ?? "" }
    private func l(_ ru: String, _ en: String) -> String { english ? en : ru }

    override init() {
        super.init()
        synth.delegate = self
    }

    func start() {
        guard !requested else { return }
        requested = true
        starting = true
        generation += 1
        let ticket = generation
        Task { [weak self] in
            guard let self else { return }
            let speech = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
            guard generation == ticket else { return }
            guard speech == .authorized else {
                fail(l("Разреши распознавание речи в настройках конфиденциальности.",
                       "Enable Speech Recognition in Privacy & Security."))
                return
            }
            guard canRecognize() else { return }
            let mic = await AVCaptureDevice.requestAccess(for: .audio)
            guard generation == ticket else { return }
            guard mic else {
                fail(l("Разреши доступ к микрофону в настройках конфиденциальности.",
                       "Enable Microphone in Privacy & Security."))
                return
            }
            connect()
        }
    }

    private func canRecognize() -> Bool {
        language = locale
        guard let local = SFSpeechRecognizer(locale: Locale(identifier: language)),
              local.supportsOnDeviceRecognition, local.isAvailable else {
            fail(l("Нет локального распознавания для \(language). Проверь язык диктовки в настройках клавиатуры или введи текст.",
                   "On-device speech unavailable for \(language). Check Dictation languages under Keyboard or type instead."))
            return false
        }
        recognizer = local
        return true
    }

    private func connect() {
        guard requested, canRecognize() else { return }
        guard !IsSecureEventInputEnabled() else { stop(); return }
        microphone = uid
        starting = true
        let token = generation
        let capture = Task.detached(priority: .userInitiated) { [stream, microphone] in
            try Self.openDevice(stream: stream, microphone: microphone)
        }
        startup = capture
        Task { [weak self] in
            let result = await capture.result
            guard let self, token == self.generation else {
                if case .success(let old) = result {
                    old?.stop()
                    old?.inputNode.removeTap(onBus: 0)
                }
                return
            }
            self.startup = nil
            self.didConnect(result)
        }
    }

    nonisolated private static func openDevice(stream: MicStream, microphone: String) throws -> AVAudioEngine? {
        guard !Task.isCancelled else { return nil }
        let audio = AVAudioEngine()
        let node = audio.inputNode
        do {
            // Voice processing is optional on some Core Audio interfaces.
            try? node.setVoiceProcessingEnabled(true)
            if !microphone.isEmpty {
                guard let input = KitoMicrophone.available().first(where: { $0.id == microphone }),
                      let unit = node.audioUnit else { throw CocoaError(.fileReadNoSuchFile) }
                var id = input.device
                let result = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global,
                                                  0, &id, UInt32(MemoryLayout.size(ofValue: id)))
                guard result == noErr else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(result)) }
            }
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.fileReadUnknown) }
            guard !Task.isCancelled else { return nil }
            node.installTap(onBus: 0, bufferSize: 1024, format: nil, block: stream.receive)
            audio.prepare()
            guard !Task.isCancelled else {
                node.removeTap(onBus: 0)
                return nil
            }
            do {
                try audio.start()
                if !Task.isCancelled { return audio }
            } catch {
                node.removeTap(onBus: 0)
                throw error
            }
            audio.stop()
            node.removeTap(onBus: 0)
            return nil
        }

    }

    private func didConnect(_ result: Result<AVAudioEngine?, Error>) {
        guard case .success(let audio?) = result else {
            recover(l("Микрофон недоступен. Проверь подключение или выбери системный вход.",
                      "Microphone unavailable. Reconnect it or choose System default."))
            return
        }
        engine = audio
        active = true
        starting = false
        let ticket = generation
        route = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                                                       object: audio, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, ticket == self.generation else { return }
                self.recover(self.l("Изменился аудиовход. Проверь микрофон.", "Audio route changed. Check the microphone."))
            }
        }
        listen()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 40_000_000)
                guard !Task.isCancelled, let self, self.generation == ticket else { return }
                self.tick()
            }
        }
    }

    private func listen() {
        guard active, let recognizer, recognizer.supportsOnDeviceRecognition else {
            fail(l("Локальное распознавание недоступно.", "On-device recognition unavailable."))
            return
        }
        clearTurn()
        let ticket = turn
        started = now
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.contextualStrings = ["Кито", "Kito", "Safari", "Finder", "Xcode", "ORVA", "Калькулятор", "стой", "отмена"]
        job = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let value = result?.bestTranscription.formattedString ?? ""
            let final = result?.isFinal == true
            Task { @MainActor in
                guard let self, ticket == self.turn else { return }
                self.receive(value, final: final, error: error)
            }
        }
        stream.replace(with: request)
    }

    private func tick() {
        if IsSecureEventInputEnabled() { stop(); return }
        if microphone != uid || language != locale {
            disconnect()
            retryCount = 0
            connect()
            return
        }
        let rms = stream.sample()
        let sensitivity = defaults.object(forKey: "sensitivity") as? Double ?? 0.5
        let threshold = pow(10.0, -1.5 - sensitivity * 1.5)
        let amplitude = min(1, sqrt(rms * 6))
        level += (amplitude - level) * (amplitude > level ? 0.65 : 0.25)
        if rms > threshold, finishing == nil { lastSignal = now }
        if now - started > 5 { retryCount = 0 }
        if let finishing {
            if now - finishing > 3 { listen() }
        } else if now - started > 50 || (receivedText && now - lastText > 0.5 && now - lastSignal > 0.85) {
            finishing = now
            stream.replace(with: nil)
        }
    }

    private func receive(_ value: String, final: Bool, error: Error?) {
        guard !IsSecureEventInputEnabled() else { stop(); return }
        if let error, !final {
            if (error as NSError).code == 1110 && now - started > 1 { listen(); return }
            recover(l("Не удалось распознать речь", "Speech recognition failed") + " · " + error.localizedDescription)
            return
        }
        let normalized = KitoUtterance.normalize(value)
        let isEcho = (speaking || now < echoUntil) && !normalized.isEmpty && echo.contains(normalized)
        if !normalized.isEmpty, !isEcho {
            receivedText = true
            lastText = now
            if defaults.bool(forKey:"wakeOnly"), KitoUtterance.addressed(value) == nil {
                if final {listen()}
                return
            }
            partial = value
            let stopPhrase = KitoUtterance.interrupts(value)
            if !interrupted, stopPhrase || speaking {
                let ticket = turn
                interrupted = true
                silence()
                onInterrupt()
                guard turn == ticket else { return }
            }
            if stopPhrase { listen(); return }
        }
        if final {
            if lastSignal >= started { latencyMS = (now - lastSignal) * 1000 }
            listen()
            if active, !normalized.isEmpty, !isEcho { onFinal(value) }
        }
    }

    private func clearTurn() {
        turn += 1
        stream.replace(with: nil)
        job?.cancel()
        job = nil
        partial = ""
        receivedText = false
        finishing = nil
        lastSignal = 0
        lastText = 0
        interrupted = false
    }

    private func disconnect() {
        generation += 1
        startup?.cancel()
        startup = nil
        timer?.cancel()
        recovery?.cancel()
        if let route { NotificationCenter.default.removeObserver(route) }
        route = nil
        clearTurn()
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        recognizer = nil
        level = 0
    }

    private func recover(_ reason: String) {
        disconnect()
        retryCount += 1
        guard retryCount <= 4 else { fail(reason); return }
        let ticket = generation
        let delay = UInt64(retryCount) * 450_000_000
        recovery = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self, ticket == self.generation else { return }
            self.connect()
        }
    }

    private func fail(_ reason: String) {
        stop()
        onError(reason)
    }

    func stop() {
        requested = false
        starting = false
        active = false
        retryCount = 0
        disconnect()
        silence()
    }

    func speak(_ text: String) {
        silence()
        guard !text.isEmpty else { return }
        let phrase = AVSpeechUtterance(string: text)
        let key = defaults.string(forKey: "speechVoice") ?? ""
        if !key.isEmpty, let voice = AVSpeechSynthesisVoice(identifier: key),
           voice.language.hasPrefix(english ? "en" : "ru") {
            phrase.voice = voice
        } else {
            phrase.voice = AVSpeechSynthesisVoice(language: locale)
        }
        phrase.rate = Float(defaults.object(forKey: "rate") as? Double ?? 0.5)
        echo = KitoUtterance.normalize(text)
        speaking = true
        output = phrase
        synth.speak(phrase)
    }

    func silence() {
        if speaking { echoUntil = now + 1.25 }
        output = nil
        speaking = false
        synth.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let identifier = ObjectIdentifier(utterance)
        Task { @MainActor [weak self] in
            guard let self, let current = self.output, ObjectIdentifier(current) == identifier else { return }
            self.output = nil
            self.echoUntil = self.now + 1.25
            self.speaking = false
        }
    }
}
