import PhotosUI
import SwiftUI
import UIKit

struct ScanHomeView: View {
    let onOpenSettings: () -> Void

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var analysisMode: AnalysisMode = .smartBoth
    @State private var analysisResult: PhotoAnalysisResult?
    @State private var isAnalyzing: Bool = false
    @State private var errorMessage: String?

    @State private var showCameraSheet: Bool = false
    @State private var showCameraUnavailableAlert: Bool = false

    @State private var settings: AISettings = AISettings.load()
    @State private var hasAPIKey: Bool = !KeychainService.loadAPIKey().isEmpty

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !hasAPIKey {
                        apiKeyBanner
                    }

                    modeSelectorCard

                    photoSelectionCard

                    if let selectedImage {
                        analyzeActionButton(for: selectedImage)
                    }

                    if let errorMessage {
                        errorCard(errorMessage)
                    }

                    if let analysisResult {
                        AnalysisResultView(
                            result: analysisResult,
                            sourceImage: selectedImage
                        )
                    } else if selectedImage == nil {
                        guideTipsCard
                    }
                }
                .padding()
            }
            .navigationTitle("拍学巴葡 pt-BR")
            .onAppear {
                settings = AISettings.load()
                hasAPIKey = !KeychainService.loadAPIKey().isEmpty
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await loadPickedPhoto(newItem)
                }
            }
            .sheet(isPresented: $showCameraSheet) {
                CameraPicker(image: $selectedImage)
                    .ignoresSafeArea()
            }
            .onChange(of: selectedImage) { _, _ in
                analysisResult = nil
                errorMessage = nil
            }
            .alert("当前设备不支持相机", isPresented: $showCameraUnavailableAlert) {
                Button("好的", role: .cancel) {}
            } message: {
                Text("模拟器或当前设备未检测到可用摄像头，请点击「从相册上传」选择照片进行识别。")
            }
        }
    }

    private var apiKeyBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "key.fill")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("尚未配置 DeepSeek API Key")
                    .font(.subheadline.bold())
                Text("请先在「设置」中填入 DeepSeek 密钥后再拍照识图。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("去设置") {
                onOpenSettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var modeSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("识别模式")
                    .font(.headline)
                Spacer()
                Text("DeepSeek: \(settings.modelName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Picker("识别模式", selection: $analysisMode) {
                ForEach(AnalysisMode.allCases) { mode in
                    Text(mode.titleZh).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(analysisMode.subtitleZh)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var photoSelectionCard: some View {
        VStack(spacing: 12) {
            if let selectedImage {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: selectedImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                    Button {
                        self.selectedImage = nil
                        self.selectedPhotoItem = nil
                        self.analysisResult = nil
                        self.errorMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.white, .black.opacity(0.6))
                            .padding(8)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "camera.metering.center.weighted")
                        .font(.system(size: 42))
                        .foregroundStyle(Color.accentColor)
                    Text("拍物品、菜单、商品包装或路牌")
                        .font(.headline)
                    Text("自动识别物体在巴西葡语怎么说，并逐词翻译、解释与发音")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                        .foregroundStyle(Color.accentColor.opacity(0.45))
                )
            }

            HStack(spacing: 12) {
                Button {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        showCameraSheet = true
                    } else {
                        showCameraUnavailableAlert = true
                    }
                } label: {
                    Label("拍照识别", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("相册上传", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func analyzeActionButton(for image: UIImage) -> some View {
        Button {
            Task {
                await runAnalysis(image: image)
            }
        } label: {
            HStack(spacing: 10) {
                if isAnalyzing {
                    ProgressView()
                        .tint(.white)
                    Text("DeepSeek 正在识别并生成巴葡解析...")
                } else {
                    Image(systemName: "sparkles")
                    Text(analysisResult == nil ? "开始识别巴西葡语" : "重新识别此照片")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isAnalyzing)
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(12)
        .background(Color.red.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var guideTipsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("怎么用拍学巴葡？")
                .font(.headline)
            Label("拍生活物品：立即学到带阴阳性冠词 (o/a) 的地道巴西葡语叫法与例句。", systemImage: "1.circle.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Label("拍葡语文字：支持整句翻译与逐词点击拆解，动词自动还原不定式原形。", systemImage: "2.circle.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Label("单词和句子全都能发音、加入笔记本，并在「单词卡片」中点按翻面背诵。", systemImage: "3.circle.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func loadPickedPhoto(_ item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                selectedImage = uiImage
                errorMessage = nil
            } else {
                errorMessage = "无法读取所选照片，请尝试其他图片。"
            }
        } catch {
            errorMessage = "读取相册图片失败：\(error.localizedDescription)"
        }
    }

    private func runAnalysis(image: UIImage) async {
        isAnalyzing = true
        errorMessage = nil
        let latestSettings = AISettings.load()
        let apiKey = KeychainService.loadAPIKey()
        settings = latestSettings
        hasAPIKey = !apiKey.isEmpty

        do {
            let result = try await DeepSeekService.analyzePhoto(
                image: image,
                mode: analysisMode,
                settings: latestSettings,
                apiKey: apiKey
            )
            analysisResult = result
        } catch {
            errorMessage = error.localizedDescription
        }
        isAnalyzing = false
    }
}
