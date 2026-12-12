import SwiftUI

/// DeepSeek 与语音设置页（DESIGN.md：纯白顶栏 + #F5F5F7 画廊卡片 + 零冗余提示词）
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
        ScrollView {
            VStack(spacing: 0) {
                headerBand

                VStack(alignment: .leading, spacing: DS.Spacing.md) {
                    deepSeekCard
                    connectionCard
                    speechCard

                    HStack {
                        Spacer()
                        Text("FotoPtBR 1.1.0 · pt-BR")
                            .font(DS.TypeFont.finePrint)
                            .tracking(-0.12)
                            .foregroundStyle(DS.Palette.inkMuted48)
                        Spacer()
                    }
                    .padding(.top, DS.Spacing.sm)
                }
                .padding(DS.Spacing.lg)
            }
        }
        .background(DS.Palette.parchment.ignoresSafeArea())
        .onAppear {
            settings = AISettings.load()
            selectedModelOption = settings.selectedOption
            customModelName = settings.modelName
            apiKey = KeychainService.loadAPIKey()
        }
    }

    private var headerBand: some View {
        Text("设置")
            .font(DS.TypeFont.displayMd)
            .tracking(-0.374)
            .foregroundStyle(DS.Palette.ink)
            .padding(.horizontal, DS.Spacing.lg)
            .padding(.top, DS.Spacing.md)
            .padding(.bottom, DS.Spacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Palette.canvas)
    }

    private var deepSeekCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("DeepSeek")
                .font(DS.TypeFont.tagline)
                .tracking(0.231)
                .foregroundStyle(DS.Palette.ink)

            HStack {
                if showAPIKey {
                    TextField("API Key (sk-...)", text: $apiKey)
                        .font(DS.TypeFont.body)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } else {
                    SecureField("API Key (sk-...)", text: $apiKey)
                        .font(DS.TypeFont.body)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Button {
                    showAPIKey.toggle()
                } label: {
                    Image(systemName: showAPIKey ? "eye.slash" : "eye")
                        .foregroundStyle(DS.Palette.inkMuted48)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(DS.Palette.pearl)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.sm)
                    .stroke(DS.Palette.hairline, lineWidth: 1)
            )
            .onChange(of: apiKey) { _, newValue in
                KeychainService.saveAPIKey(newValue)
            }

            HStack(spacing: DS.Spacing.xs) {
                ForEach(DeepSeekModelOption.allCases) { option in
                    let chipTitle = option == .custom ? "自定义" : option.rawValue
                    AppleOptionChip(
                        title: chipTitle,
                        isSelected: selectedModelOption == option
                    ) {
                        selectedModelOption = option
                        if option != .custom {
                            settings.modelName = option.rawValue
                            customModelName = option.rawValue
                        }
                        persistAll()
                    }
                }
            }

            if selectedModelOption == .custom {
                TextField("模型名称", text: $customModelName)
                    .font(DS.TypeFont.body)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(DS.Palette.pearl)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.sm)
                            .stroke(DS.Palette.hairline, lineWidth: 1)
                    )
                    .onChange(of: customModelName) { _, newValue in
                        settings.modelName = newValue
                        persistAll()
                    }
            }

            TextField("Base URL", text: $settings.baseURL)
                .font(DS.TypeFont.caption)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(DS.Palette.pearl)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.sm)
                        .stroke(DS.Palette.hairline, lineWidth: 1)
                )
                .onChange(of: settings.baseURL) { _, _ in
                    persistAll()
                }

            Toggle(isOn: $settings.enableLocalVisionAssist) {
                Text("Apple Vision 辅助")
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)
            }
            .tint(DS.Palette.primary)
            .onChange(of: settings.enableLocalVisionAssist) { _, _ in
                persistAll()
            }
        }
        .appleUtilityCard(padding: DS.Spacing.lg)
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.sm) {
            HStack {
                ApplePrimaryPillButton(
                    title: isTesting ? "测试中" : "测试连接",
                    isLoading: isTesting
                ) {
                    Task {
                        await runConnectionTest()
                    }
                }
                .disabled(isTesting)

                Spacer()
            }

            if let testStatusMessage {
                Text(testStatusMessage)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(testSucceeded ? DS.Palette.primary : DS.Palette.ink)
            }
        }
        .appleUtilityCard(padding: DS.Spacing.lg)
    }

    private var speechCard: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            Text("发音")
                .font(DS.TypeFont.tagline)
                .tracking(0.231)
                .foregroundStyle(DS.Palette.ink)

            Toggle(isOn: $settings.preferSlowSpeech) {
                Text("默认慢速")
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)
            }
            .tint(DS.Palette.primary)
            .onChange(of: settings.preferSlowSpeech) { _, _ in
                persistAll()
            }

            AppleSecondaryPillButton(
                title: "试听发音",
                systemImage: "speaker.wave.2"
            ) {
                speechService.speak(
                    "Olá! Vamos aprender português do Brasil juntos!",
                    slow: settings.preferSlowSpeech,
                    key: "settings_sample"
                )
            }
        }
        .appleUtilityCard(padding: DS.Spacing.lg)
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
