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

    @State private var hasAPIKey: Bool = !KeychainService.loadAPIKey().isEmpty

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Edge-to-edge 纯白顶栏
                headerBand

                // 全画幅浅灰画廊舞台 (#F5F5F7)
                galleryStage
            }
        }
        .background(DS.Palette.parchment.ignoresSafeArea())
        .onAppear {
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
        .alert("相机不可用", isPresented: $showCameraUnavailableAlert) {
            Button("好", role: .cancel) {}
        }
    }

    private var headerBand: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text("识图")
                    .font(DS.TypeFont.displayMd)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.ink)

                Spacer()

                if !hasAPIKey {
                    Button("配置密钥") {
                        onOpenSettings()
                    }
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
                    .foregroundStyle(DS.Palette.primary)
                }
            }

            HStack(spacing: DS.Spacing.xs) {
                ForEach(AnalysisMode.allCases) { mode in
                    AppleOptionChip(
                        title: mode.titleZh,
                        isSelected: analysisMode == mode
                    ) {
                        analysisMode = mode
                    }
                }
                Spacer()
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.top, DS.Spacing.md)
        .padding(.bottom, DS.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DS.Palette.canvas)
    }

    private var galleryStage: some View {
        VStack(spacing: DS.Spacing.lg) {
            if let selectedImage {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: selectedImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))
                        .applePhotoShadow()

                    AppleCircularIconButton(systemImage: "xmark") {
                        self.selectedImage = nil
                        self.selectedPhotoItem = nil
                        self.analysisResult = nil
                        self.errorMessage = nil
                    }
                    .padding(DS.Spacing.xs)
                }
                .padding(.top, DS.Spacing.md)

                HStack(spacing: DS.Spacing.sm) {
                    ApplePrimaryPillButton(
                        title: isAnalyzing ? "识别中" : "识别",
                        systemImage: isAnalyzing ? nil : "sparkle.magnifyingglass",
                        isLoading: isAnalyzing
                    ) {
                        Task {
                            await runAnalysis(image: selectedImage)
                        }
                    }
                    .disabled(isAnalyzing)

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Text("重选")
                            .font(DS.TypeFont.body)
                            .tracking(-0.374)
                            .foregroundStyle(DS.Palette.primary)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 11)
                            .frame(minHeight: 44)
                            .background(DS.Palette.canvas)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(DS.Palette.primary, lineWidth: 1)
                            )
                    }
                    .buttonStyle(AppleScaleButtonStyle())
                }
            } else {
                VStack(spacing: DS.Spacing.lg) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(DS.Palette.ink)
                        .padding(.top, DS.Spacing.xxl)

                    HStack(spacing: DS.Spacing.sm) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Text("相册选图")
                                .font(DS.TypeFont.body)
                                .tracking(-0.374)
                                .foregroundStyle(DS.Palette.canvas)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 11)
                                .frame(minHeight: 44)
                                .background(DS.Palette.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(AppleScaleButtonStyle())

                        AppleSecondaryPillButton(
                            title: "拍照",
                            fillColor: DS.Palette.parchment
                        ) {
                            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                showCameraSheet = true
                            } else {
                                showCameraUnavailableAlert = true
                            }
                        }
                    }
                    .padding(.bottom, DS.Spacing.xxl)
                }
                .frame(maxWidth: .infinity)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
                    .foregroundStyle(DS.Palette.ink)
                    .appleUtilityCard(padding: DS.Spacing.md)
            }

            if let analysisResult {
                AnalysisResultView(
                    result: analysisResult,
                    sourceImage: selectedImage
                )
            }
        }
        .padding(.horizontal, DS.Spacing.lg)
        .padding(.bottom, DS.Spacing.xxl)
        .frame(maxWidth: .infinity)
    }

    private func loadPickedPhoto(_ item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                selectedImage = uiImage
                errorMessage = nil
            } else {
                errorMessage = "无法读取图片"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runAnalysis(image: UIImage) async {
        isAnalyzing = true
        errorMessage = nil
        let latestSettings = AISettings.load()
        let apiKey = KeychainService.loadAPIKey()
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
