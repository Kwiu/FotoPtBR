import Foundation
import UIKit
import Vision

/// 端侧 Apple Vision 提取到的文字与画面物体标签，用于辅助 DeepSeek 提升小字 OCR 与降级兜底
struct LocalVisionHint: Sendable {
    let recognizedLines: [String]
    let sceneLabels: [String]

    var isEmpty: Bool {
        recognizedLines.isEmpty && sceneLabels.isEmpty
    }

    var promptSummary: String {
        var parts: [String] = []
        if !recognizedLines.isEmpty {
            parts.append("端侧 OCR 提取到的文字行：\n" + recognizedLines.map { "- \($0)" }.joined(separator: "\n"))
        }
        if !sceneLabels.isEmpty {
            parts.append("端侧图像分类参考标签（英文）：" + sceneLabels.joined(separator: ", "))
        }
        return parts.joined(separator: "\n\n")
    }
}

/// 苹果原生 Vision 离线辅助提取器（零网络依赖）
enum LocalVisionExtractor {
    static func extractHints(from image: UIImage) async -> LocalVisionHint {
        guard let cgImage = image.cgImage else {
            return LocalVisionHint(recognizedLines: [], sceneLabels: [])
        }

        return await Task.detached(priority: .userInitiated) {
            var lines: [String] = []
            var labels: [String] = []

            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLevel = .accurate
            textRequest.usesLanguageCorrection = true
            textRequest.recognitionLanguages = ["pt-BR", "pt-PT", "en-US"]

            let classifyRequest = VNClassifyImageRequest()

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([textRequest, classifyRequest])
                if let textObs = textRequest.results {
                    lines = textObs.compactMap { $0.topCandidates(1).first?.string }
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                }
                if let classObs = classifyRequest.results {
                    labels = classObs
                        .filter { $0.confidence >= 0.20 }
                        .prefix(6)
                        .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }
                }
            } catch {
                // 部分模拟器或异常图像可能不支持分类请求，降级仅尝试文本识别
                let textOnlyHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                try? textOnlyHandler.perform([textRequest])
                if let textObs = textRequest.results {
                    lines = textObs.compactMap { $0.topCandidates(1).first?.string }
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                }
            }

            return LocalVisionHint(recognizedLines: lines, sceneLabels: labels)
        }.value
    }
}
