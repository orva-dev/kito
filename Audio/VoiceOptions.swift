import AVFoundation
import CoreAudio
import SwiftUI

struct KitoMicrophone: Identifiable {
    let id: String
    let device: AudioDeviceID
    let name: String

    // Core Audio UIDs survive reboots. AudioDeviceIDs are only valid on the current route.
    static func available() -> [Self] {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard !ids.isEmpty, AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { device in
            address.mSelector = kAudioDevicePropertyStreams
            address.mScope = kAudioDevicePropertyScopeInput
            guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr, size > 0 else { return nil }
            func read(_ key: AudioObjectPropertySelector) -> String? {
                var property = AudioObjectPropertyAddress(mSelector: key, mScope: kAudioObjectPropertyScopeGlobal,
                                                          mElement: kAudioObjectPropertyElementMain)
                var result: Unmanaged<CFString>?
                var bytes = UInt32(MemoryLayout.size(ofValue: result))
                guard AudioObjectGetPropertyData(device, &property, 0, nil, &bytes, &result) == noErr else { return nil }
                return result?.takeRetainedValue() as String?
            }
            guard let uid = read(kAudioDevicePropertyDeviceUID), let name = read(kAudioObjectPropertyName) else { return nil }
            return Self(id: uid, device: device, name: name)
        }
    }
}

private typealias AudioState<T> = SwiftUI.State<T>

struct VoiceOptions: View {
    @AppStorage("english") private var english = false
    @AppStorage("microphoneUID") private var microphone = ""
    @AppStorage("sensitivity") private var sensitivity = 0.5
    @AppStorage("rate") private var rate = 0.5
    @AppStorage("speechVoice") private var selected = ""
    @AudioState private var inputs: [KitoMicrophone] = []
    @AudioState private var voices: [AVSpeechSynthesisVoice] = []

    var body: some View {
        Group {
            Picker(english ? "Microphone" : "Микрофон", selection: $microphone) {
                Text(english ? "System default" : "Системный").tag("")
                ForEach(inputs) { Text($0.name).tag($0.id) }
                if microphone != "", !inputs.contains(where: { $0.id == microphone }) {
                    Text(english ? "Disconnected" : "Отключён").tag(microphone)
                }
            }
            Slider(value: $sensitivity, in: 0...1) { Text(english ? "Sensitivity" : "Чувствительность") }
            Picker(english ? "Voice" : "Голос", selection: $selected) {
                Text(english ? "Automatic" : "Автоматически").tag("")
                ForEach(voices, id: \.identifier) { voice in
                    Text("\(voice.name) · \(voice.language)").tag(voice.identifier)
                }
                if selected != "", !voices.contains(where: { $0.identifier == selected }) {
                    Text(english ? "Automatic for this language" : "По языку системы").tag(selected)
                }
            }
            Slider(value: $rate, in: 0.3...0.65) { Text(english ? "Speech rate" : "Темп речи") }
            Text(english ? "Recognition stays on this Mac. Install the selected dictation language in System Settings → Keyboard if needed." :
                    "Речь распознаётся на Mac. При необходимости установи язык диктовки в системных настройках клавиатуры.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear { refresh() }
        .onChange(of: english) { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasConnectedNotification)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasDisconnectedNotification)) { _ in refresh() }
    }

    private func refresh() {
        inputs = KitoMicrophone.available()
        voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(english ? "en" : "ru") }
    }
}
