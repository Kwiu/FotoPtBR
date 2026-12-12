import XCTest
@testable import FotoPtBR

final class AnalysisDecodingTests: XCTestCase {
    func testSanitizeAndDecodeFullAnalysisJSON() throws {
        let wrappedResponse = """
        ```json
        {
          "sceneSummaryZh": "巴西咖啡店桌面上的橙汁与咖啡杯",
          "objects": [
            {
              "namePtBr": "o suco de laranja",
              "lemma": "suco",
              "gender": "阳性 (m.)",
              "pluralPtBr": "os sucos de laranja",
              "meaningZh": "橙汁",
              "pronunciationTipZh": "suco 重音在 su",
              "usageNoteZh": "巴西日常点果汁用 suco",
              "examplePtBr": "Quero um suco de laranja.",
              "exampleZh": "我想要一杯橙汁。"
            }
          ],
          "textSegments": [
            {
              "sentencePtBr": "Café fresco hoje!",
              "translationZh": "今日新鲜咖啡！",
              "grammarSummaryZh": "形容词 fresco 修饰阳性名词 café。",
              "words": [
                {
                  "surface": "Café",
                  "lemma": "café",
                  "partOfSpeech": "阳性名词",
                  "meaningZh": "咖啡",
                  "explanationZh": "阳性单数名词"
                },
                {
                  "surface": "fresco",
                  "lemma": "fresco",
                  "partOfSpeech": "形容词",
                  "meaningZh": "新鲜的",
                  "explanationZh": "与阳性单数名词保持一致"
                },
                {
                  "surface": "hoje",
                  "lemma": "hoje",
                  "partOfSpeech": "时间副词",
                  "meaningZh": "今天",
                  "explanationZh": "h 不发音，发类似 /ˈoʒi/ 的音"
                }
              ]
            }
          ]
        }
        ```
        """

        let cleaned = PhotoAnalysisResult.sanitizeJSONString(wrappedResponse)
        let data = try XCTUnwrap(cleaned.data(using: .utf8))
        let decoded = try JSONDecoder().decode(PhotoAnalysisResult.self, from: data)

        XCTAssertEqual(decoded.sceneSummaryZh, "巴西咖啡店桌面上的橙汁与咖啡杯")
        XCTAssertEqual(decoded.objects.count, 1)
        XCTAssertEqual(decoded.objects.first?.namePtBr, "o suco de laranja")
        XCTAssertEqual(decoded.textSegments.count, 1)
        XCTAssertEqual(decoded.textSegments.first?.words.count, 3)
        XCTAssertEqual(decoded.textSegments.first?.words.last?.surface, "hoje")
    }

    func testDecodeResilientToMissingOptionalFields() throws {
        let minimalJSON = """
        {
          "objects": [
            {
              "namePtBr": "o celular",
              "meaningZh": "手机"
            }
          ]
        }
        """
        let data = try XCTUnwrap(minimalJSON.data(using: .utf8))
        let decoded = try JSONDecoder().decode(PhotoAnalysisResult.self, from: data)

        XCTAssertEqual(decoded.sceneSummaryZh, "")
        XCTAssertEqual(decoded.objects.count, 1)
        XCTAssertEqual(decoded.objects.first?.lemma, "")
        XCTAssertEqual(decoded.textSegments.count, 0)
    }

    func testAISettingsEndpointNormalization() {
        let defaultSettings = AISettings()
        XCTAssertEqual(
            defaultSettings.chatCompletionsURL?.absoluteString,
            "https://api.deepseek.com/chat/completions"
        )

        let trailingSlash = AISettings(baseURL: "https://api.deepseek.com/", modelName: "deepseek-chat")
        XCTAssertEqual(
            trailingSlash.chatCompletionsURL?.absoluteString,
            "https://api.deepseek.com/chat/completions"
        )

        let alreadyComplete = AISettings(baseURL: "https://custom.example.com/v1/chat/completions", modelName: "deepseek-flash")
        XCTAssertEqual(
            alreadyComplete.chatCompletionsURL?.absoluteString,
            "https://custom.example.com/v1/chat/completions"
        )
    }

    func testStarterFlashcardsIntegrity() {
        XCTAssertEqual(NoteItem.starterSeeds.count, 6)
        for seed in NoteItem.starterSeeds {
            let item = seed.toNoteItem()
            XCTAssertFalse(item.ptBrText.isEmpty)
            XCTAssertFalse(item.meaningZh.isEmpty)
            XCTAssertFalse(item.explanationZh.isEmpty)
            XCTAssertFalse(item.isMastered)
            item.markReviewed(mastered: true)
            XCTAssertEqual(item.reviewCount, 1)
            XCTAssertTrue(item.isMastered)
            XCTAssertNotNil(item.lastReviewedAt)
        }
    }
}
