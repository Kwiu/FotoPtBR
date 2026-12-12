import AVFoundation
import Foundation

/// 巴西葡萄牙语 (pt-BR) 全场景双速语音朗读服务
@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var speakingUtteranceKey: String?

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// 朗读指定巴葡单词或句子，自动配置 AVAudioSession 以确保静音开关下也可播放
    func speak(_ text: String, slow: Bool, key: String? = nil) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        let targetKey = key ?? cleaned
        if synthesizer.isSpeaking && speakingUtteranceKey == targetKey {
            stop()
            return
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        configureAudioSession()

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = preferredBrazilianVoice()
        utterance.rate = slow ? 0.34 : 0.48
        utterance.pitchMultiplier = 1.0
        utterance.postUtteranceDelay = 0.05

        speakingUtteranceKey = targetKey
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        speakingUtteranceKey = nil
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    private func preferredBrazilianVoice() -> AVSpeechSynthesisVoice? {
        if let exact = AVSpeechSynthesisVoice(language: "pt-BR") {
            return exact
        }
        return AVSpeechSynthesisVoice.speechVoices().first {
            $0.language.lowercased().hasPrefix("pt-br")
        } ?? AVSpeechSynthesisVoice(language: "pt-PT")
    }

    // MARK: - AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.speakingUtteranceKey = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.speakingUtteranceKey = nil
        }
    }
}
