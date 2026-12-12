import SwiftUI

/// DeepSeek AI 与巴葡朗读设置页
struct SettingsView: View {
    @EnvironmentObject private var speechService: SpeechService

    @State private var settings: AISettings = AISettings.load()
    @State private var selectedModelOption: DeepSeekModelOption = AISettings.load().selectedOption
    @State private var customModelName: String = AISettings.load().modelName
    @State private var apiKey: String = KeychainService.loadAPIKey()
    @State private var showAPIKey: Bool = false

    @State private var isTesting: Bool = false
    @State private var testStatusMessage: String?
    @State private var testSucceeded: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        if showAPIKey {
                            TextField("输入 DeepSeek API Key (sk-...)", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("输入 DeepSeek API Key (sk-...)", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        Button {
                            showAPIKey.toggle()
                        } label: {
                            Image(systemName: showAPIKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Picker("DeepSeek 模型", selection: $selectedModelOption) {
                        ForEach(DeepSeekModelOption.allCases) { option in
                            Text(option.titleZh).tag(option)
                        }
                    }
                    .onChange(of: selectedModelOption) { _, newValue in
                        if newValue != .custom {
                            settings.modelName = newValue.rawValue
                            customModelName = newValue.rawValue
                        }
                        persistAll()
                    }

                    if selectedModelOption == .custom {
                        TextField("自定义模型名（如 deepseek-flash）", text: $customModelName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onChange(of: customModelName) { _, newValue in
                                settings.modelName = newValue
                                persistAll()
                            }
                    }

                    TextField("接口 Base URL", text: $settings.baseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: settings.baseURL) { _, _ in
                            persistAll()
                        }

                    Toggle("启用 Apple Vision 端侧辅助提取", isOn: $settings.enableLocalVisionAssist)
                        .onChange(of: settings.enableLocalVisionAssist) { _, _ in
                            persistAll()
                        }
                } header: {
                    Text("DeepSeek AI 接入配置")
                } footer: {
                    Text("API Key 仅保存在您的 iPhone 系统 Keychain 中。默认使用 deepseek-flash 进行多模态识图；若切换为 deepseek-chat，将自动协同端侧 Apple Vision 提取图片文字与物体标签后再解析。")
                }
                .onChange(of: apiKey) { _, newValue in
                    KeychainService.saveAPIKey(newValue)
                }

                Section("连通性测试") {
                    Button {
                        Task {
                            await runConnectionTest()
                        }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                            } else {
                                Image(systemName: "network")
                            }
                            Text(isTesting ? "正在测试 DeepSeek 连接..." : "测试 DeepSeek 连接")
                        }
                    }
                    .disabled(isTesting)

                    if let testStatusMessage {
                        Text(testStatusMessage)
                            .font(.subheadline)
                            .foregroundStyle(testSucceeded ? .green : .red)
                    }
                }

                Section {
                    Toggle("默认优先慢速跟读", isOn: $settings.preferSlowSpeech)
                        .onChange(of: settings.preferSlowSpeech) { _, _ in
                            persistAll()
                        }

                    Button {
                        speechService.speak(
                            "Olá! Vamos aprender português do Brasil juntos!",
                            slow: settings.preferSlowSpeech,
                            key: "settings_sample"
                        )
                    } label: {
                        Label("试听地道巴西葡语发音 (pt-BR)", systemImage: "speaker.wave.2.fill")
                    }
                } header: {
                    Text("巴西葡语语音 (pt-BR)")
                } footer: {
                    Text("所有识别出的单词、例句、整句与单词卡片均支持一键标准/慢速发音。")
                }

                Section("关于拍学巴葡") {
                    LabeledContent("版本", value: "v1.0.0")
                    LabeledContent("目标语言", value: "巴西葡萄牙语 (pt-BR)")
                    LabeledContent("AI 服务", value: "DeepSeek")
                }
            }
            .navigationTitle("设置")
            .onAppear {
                settings = AISettings.load()
                selectedModelOption = settings.selectedOption
                customModelName = settings.modelName
                apiKey = KeychainService.loadAPIKey()
            }
        }
    }

    private func persistAll() {
        settings.save()
    }

    private func runConnectionTest() async {
        persistAll()
        KeychainService.saveAPIKey(apiKey)
        isTesting = true
        testStatusMessage = nil

        do {
            let reply = try await DeepSeekService.testConnection(apiKey: apiKey, settings: settings)
            testSucceeded = true
            testStatusMessage = reply
        } catch {
            testSucceeded = false
            testStatusMessage = error.localizedDescription
        }

        isTesting = false
    }
}
