import Foundation
import UIKit

enum DeepSeekError: LocalizedError {
    case missingAPIKey
    case invalidEndpointURL
    case imageEncodingFailed
    case visionUnsupportedNeedsFlash(String)
    case httpError(statusCode: Int, message: String)
    case emptyResponse
    case invalidJSONResponse(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "请先前往「设置」页面填写您的 DeepSeek API Key。"
        case .invalidEndpointURL:
            return "DeepSeek 接口地址无效，请在「设置」中检查 Base URL。"
        case .imageEncodingFailed:
            return "照片压缩编码失败，请换一张清晰图片重试。"
        case .visionUnsupportedNeedsFlash(let detail):
            return "当前模型不支持直接看图，且本地未能提取出足够文本/物体线索（\(detail)）。请在「设置」中将模型切换为 deepseek-flash。"
        case .httpError(let statusCode, let message):
            return "DeepSeek 请求失败 (HTTP \(statusCode))：\(message)"
        case .emptyResponse:
            return "DeepSeek 返回了空内容，请稍后重试。"
        case .invalidJSONResponse(let raw):
            let preview = String(raw.prefix(160))
            return "DeepSeek 返回格式无法解析为学习卡片 JSON：\(preview)"
        }
    }
}

/// DeepSeek 多模态识图与巴西葡萄牙语 (pt-BR) 逐词教学解析服务
enum DeepSeekService {
    private struct ChatCompletionResponse: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String?
            }
            let message: Message
        }
        let choices: [Choice]
    }

    private struct APIErrorEnvelope: Decodable {
        struct APIErrorDetail: Decodable {
            let message: String?
        }
        let error: APIErrorDetail?
    }

    static func analyzePhoto(
        image: UIImage,
        mode: AnalysisMode,
        settings: AISettings,
        apiKey: String
    ) async throws -> PhotoAnalysisResult {
        let cleanedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedKey.isEmpty else {
            throw DeepSeekError.missingAPIKey
        }
        guard let url = settings.chatCompletionsURL else {
            throw DeepSeekError.invalidEndpointURL
        }
        guard let jpegData = ImageStorageService.prepareImageForAI(image) else {
            throw DeepSeekError.imageEncodingFailed
        }

        let localHints: LocalVisionHint
        if settings.enableLocalVisionAssist || settings.modelName.trimmingCharacters(in: .whitespacesAndNewlines) == "deepseek-chat" {
            localHints = await LocalVisionExtractor.extractHints(from: image)
        } else {
            localHints = LocalVisionHint(recognizedLines: [], sceneLabels: [])
        }

        let modelName = settings.modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AISettings.defaultModelName
            : settings.modelName.trimmingCharacters(in: .whitespacesAndNewlines)

        let systemPrompt = buildSystemPrompt(mode: mode)
        let userPrompt = buildUserPrompt(mode: mode, localHints: localHints)

        // 若用户显式选择文本模型 deepseek-chat，则直接通过端侧 Vision 线索请求纯文本接口
        if modelName == "deepseek-chat" {
            if localHints.isEmpty {
                throw DeepSeekError.visionUnsupportedNeedsFlash("未检测到清晰文字或常见物体标签")
            }
            return try await performTextOnlyRequest(
                url: url,
                apiKey: cleanedKey,
                model: modelName,
                systemPrompt: systemPrompt,
                userPrompt: userPrompt
            )
        }

        // 默认使用 deepseek-flash 多模态 image_url 接口
        do {
            let base64String = jpegData.base64EncodedString()
            return try await performVisionRequest(
                url: url,
                apiKey: cleanedKey,
                model: modelName,
                systemPrompt: systemPrompt,
                userPrompt: userPrompt,
                base64JPEG: base64String
            )
        } catch let DeepSeekError.httpError(code, msg) where (code == 400 || code == 422) && !localHints.isEmpty {
            // 若中转网关或兼容模型拒绝 image_url，自动借助端侧 Vision 线索降级为纯文本解析
            let fallbackModel = modelName == "deepseek-flash" ? "deepseek-chat" : modelName
            do {
                return try await performTextOnlyRequest(
                    url: url,
                    apiKey: cleanedKey,
                    model: fallbackModel,
                    systemPrompt: systemPrompt,
                    userPrompt: userPrompt
                )
            } catch {
                throw DeepSeekError.httpError(statusCode: code, message: msg)
            }
        }
    }

    /// 测试 DeepSeek API Key 与模型连通性
    static func testConnection(apiKey: String, settings: AISettings) async throws -> String {
        let cleanedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedKey.isEmpty else {
            throw DeepSeekError.missingAPIKey
        }
        guard let url = settings.chatCompletionsURL else {
            throw DeepSeekError.invalidEndpointURL
        }
        let modelName = settings.modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AISettings.defaultModelName
            : settings.modelName.trimmingCharacters(in: .whitespacesAndNewlines)

        let payload: [String: Any] = [
            "model": modelName,
            "response_format": ["type": "json_object"],
            "temperature": 0.1,
            "max_tokens": 80,
            "messages": [
                ["role": "system", "content": "You reply only in valid JSON."],
                ["role": "user", "content": "Return JSON: {\"status\":\"ok\",\"greeting\":\"Olá do Brasil!\"}"]
            ]
        ]

        let rawContent = try await sendChatRequest(url: url, apiKey: cleanedKey, payload: payload)
        let sanitized = PhotoAnalysisResult.sanitizeJSONString(rawContent)
        guard let data = sanitized.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return "连接成功！DeepSeek (\(modelName)) 已响应。"
        }
        let greeting = dict["greeting"] as? String ?? "Olá!"
        return "连接成功！模型 \(modelName) 响应正常：\(greeting)"
    }

    // MARK: - Private Helpers

    private static func performVisionRequest(
        url: URL,
        apiKey: String,
        model: String,
        systemPrompt: String,
        userPrompt: String,
        base64JPEG: String
    ) async throws -> PhotoAnalysisResult {
        let payload: [String: Any] = [
            "model": model,
            "response_format": ["type": "json_object"],
            "temperature": 0.2,
            "messages": [
                [
                    "role": "system",
                    "content": systemPrompt
                ],
                [
                    "role": "user",
                    "content": [
                        [
                            "type": "text",
                            "text": userPrompt
                        ],
                        [
                            "type": "image_url",
                            "image_url": [
                                "url": "data:image/jpeg;base64,\(base64JPEG)"
                            ]
                        ]
                    ]
                ]
            ]
        ]

        let rawContent = try await sendChatRequest(url: url, apiKey: apiKey, payload: payload)
        return try decodeAnalysisResult(from: rawContent)
    }

    private static func performTextOnlyRequest(
        url: URL,
        apiKey: String,
        model: String,
        systemPrompt: String,
        userPrompt: String
    ) async throws -> PhotoAnalysisResult {
        let payload: [String: Any] = [
            "model": model,
            "response_format": ["type": "json_object"],
            "temperature": 0.2,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]

        let rawContent = try await sendChatRequest(url: url, apiKey: apiKey, payload: payload)
        return try decodeAnalysisResult(from: rawContent)
    }

    private static func sendChatRequest(
        url: URL,
        apiKey: String,
        payload: [String: Any]
    ) async throws -> String {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw DeepSeekError.emptyResponse
        }

        guard (200...299).contains(http.statusCode) else {
            let decodedErr = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data)
            let serverMsg = decodedErr?.error?.message
                ?? String(data: data, encoding: .utf8)
                ?? "未知服务端错误"
            throw DeepSeekError.httpError(statusCode: http.statusCode, message: serverMsg)
        }

        let envelope = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = envelope.choices.first?.message.content,
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DeepSeekError.emptyResponse
        }
        return content
    }

    private static func decodeAnalysisResult(from rawContent: String) throws -> PhotoAnalysisResult {
        let sanitized = PhotoAnalysisResult.sanitizeJSONString(rawContent)
        guard let data = sanitized.data(using: .utf8) else {
            throw DeepSeekError.invalidJSONResponse(rawContent)
        }
        do {
            return try JSONDecoder().decode(PhotoAnalysisResult.self, from: data)
        } catch {
            throw DeepSeekError.invalidJSONResponse(rawContent)
        }
    }

    private static func buildSystemPrompt(mode: AnalysisMode) -> String {
        let modeInstruction: String
        switch mode {
        case .smartBoth:
            modeInstruction = "同时完成两项任务：1) 识别图片中 1~5 个主要物体并输出 objects；2) 提取图片中的所有葡萄牙语/外语可见文字（如有）并按自然句拆分放入 textSegments 进行整句翻译与逐词拆解。"
        case .objectsOnly:
            modeInstruction = "仅专注识别图片中 1~5 个主要物体并填充 objects 数组，textSegments 保持为空数组 []。"
        case .textOnly:
            modeInstruction = "仅专注提取图片中的可见文字并按自然句拆分放入 textSegments 进行整句翻译与逐词精解，objects 保持为空数组 []。"
        }

        return """
        你是一位精通【巴西葡萄牙语 (pt-BR)】与中文教学的双语导师。
        请严格遵守以下教学与输出规则，且只能输出合法的 JSON 对象（不要输出任何 Markdown 解释文字）：
        1. 语言锁定为地道【巴西葡萄牙语 (pt-BR)】，严禁使用欧洲葡萄牙语词汇（例如手机用 o celular 而非 telemóvel，果汁用 o suco 而非 sumo，公交车用 o ônibus 而非 autocarro，冰箱用 a geladeira 而非 frigorífico）。
        2. 所有识别出的物体名词（namePtBr）必须携带巴西葡语定冠词（o / a / os / as），方便学习者记忆阴阳性。
        3. 若图片文字出现其他语种或缩写，请忠实转录原文并结合巴葡语境翻译与解释；若是巴西葡语文字，必须进行逐词（words）拆解：
           - surface：句中出现的原始词形
           - lemma：词典原形（动词必须给出不定式原形，如 estou -> estar；缩合介词写出展开形式如 no -> em + o）
           - partOfSpeech：词性及阴阳性/数/时态人称（用中文标注，如“动词 · 现在时第一人称单数”）
           - meaningZh：该词在当前句中的准确中文意思
           - explanationZh：给中文母语者的简明语法与用法解释
        4. 任务模式：\(modeInstruction)
        5. 严格按照以下 JSON 结构键名返回：
        {
          "sceneSummaryZh": "用一句简洁中文概括照片内容",
          "objects": [
            {
              "namePtBr": "带定冠词的巴葡名称，如 a xícara de café",
              "lemma": "核心词典原形，如 xícara",
              "gender": "阳性 (m.) 或 阴性 (f.)",
              "pluralPtBr": "带冠词复数形式，如 as xícaras de café",
              "meaningZh": "中文意思",
              "pronunciationTipZh": "巴葡拼读与重音提示",
              "usageNoteZh": "巴西日常用法小贴士",
              "examplePtBr": "1句地道巴葡日常例句",
              "exampleZh": "例句中文翻译"
            }
          ],
          "textSegments": [
            {
              "sentencePtBr": "图中识别出的巴葡句子",
              "translationZh": "地道中文整句翻译",
              "grammarSummaryZh": "该句句型与巴葡用法简析",
              "words": [
                {
                  "surface": "句中词形",
                  "lemma": "词典原形",
                  "partOfSpeech": "词性与语法标签",
                  "meaningZh": "该词在句中的中文意思",
                  "explanationZh": "语法与用法详细解释"
                }
              ]
            }
          ]
        }
        """
    }

    private static func buildUserPrompt(mode: AnalysisMode, localHints: LocalVisionHint) -> String {
        var prompt = "请分析这张照片，模式为【\(mode.titleZh)】，并按要求返回 json 格式的巴西葡萄牙语 (pt-BR) 学习解析。"
        if !localHints.isEmpty {
            prompt += "\n\n以下为端侧 Apple Vision 预提取线索，可辅助核对小字拼写与物体：\n\(localHints.promptSummary)"
        }
        return prompt
    }
}
