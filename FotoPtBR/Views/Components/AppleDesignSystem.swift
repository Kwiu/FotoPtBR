import SwiftUI

/// 严格依据 DESIGN.md (Apple Gallery) 定义的色彩、排版、圆角、间距与无阴影规范
enum DS {
    enum Palette {
        static let primary = Color(red: 0x00 / 255.0, green: 0x66 / 255.0, blue: 0xCC / 255.0)       // #0066CC
        static let primaryFocus = Color(red: 0x00 / 255.0, green: 0x71 / 255.0, blue: 0xE3 / 255.0)  // #0071E3
        static let primaryOnDark = Color(red: 0x29 / 255.0, green: 0x97 / 255.0, blue: 0xFF / 255.0) // #2997FF

        static let ink = Color(red: 0x1D / 255.0, green: 0x1D / 255.0, blue: 0x1F / 255.0)           // #1D1D1F
        static let inkMuted80 = Color(red: 0x33 / 255.0, green: 0x33 / 255.0, blue: 0x33 / 255.0)    // #333333
        static let inkMuted48 = Color(red: 0x7A / 255.0, green: 0x7A / 255.0, blue: 0x7A / 255.0)    // #7A7A7A
        static let bodyMuted = Color(red: 0xCC / 255.0, green: 0xCC / 255.0, blue: 0xCC / 255.0)     // #CCCCCC

        static let dividerSoft = Color(red: 0xF0 / 255.0, green: 0xF0 / 255.0, blue: 0xF0 / 255.0)   // #F0F0F0
        static let hairline = Color(red: 0xE0 / 255.0, green: 0xE0 / 255.0, blue: 0xE0 / 255.0)      // #E0E0E0

        static let canvas = Color.white                                                               // #FFFFFF
        static let parchment = Color(red: 0xF5 / 255.0, green: 0xF5 / 255.0, blue: 0xF7 / 255.0)     // #F5F5F7
        static let pearl = Color(red: 0xFA / 255.0, green: 0xFA / 255.0, blue: 0xFC / 255.0)         // #FAFAFC
        static let tileDark = Color(red: 0x27 / 255.0, green: 0x27 / 255.0, blue: 0x29 / 255.0)      // #272729
        static let chipTranslucent = Color(red: 0xD2 / 255.0, green: 0xD2 / 255.0, blue: 0xD7 / 255.0).opacity(0.64)
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let md: CGFloat = 11
        static let lg: CGFloat = 18
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 17
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    enum TypeFont {
        static let displayMd = Font.system(size: 34, weight: .semibold)
        static let lead = Font.system(size: 28, weight: .semibold)
        static let leadAiry = Font.system(size: 24, weight: .light)
        static let tagline = Font.system(size: 21, weight: .semibold)
        static let bodyStrong = Font.system(size: 17, weight: .semibold)
        static let body = Font.system(size: 17, weight: .regular)
        static let captionStrong = Font.system(size: 14, weight: .semibold)
        static let caption = Font.system(size: 14, weight: .regular)
        static let finePrint = Font.system(size: 12, weight: .regular)
    }
}

/// DESIGN.md 全局按压微交互：scale(0.95)
struct AppleScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// 主要蓝色胶囊按钮 (#0066CC, full pill, 17pt regular)
struct ApplePrimaryPillButton: View {
    let title: String
    var systemImage: String? = nil
    var isLoading: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(DS.Palette.canvas)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .regular))
                }
                Text(title)
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
            }
            .foregroundStyle(DS.Palette.canvas)
            .padding(.horizontal, 22)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .background(DS.Palette.primary)
            .clipShape(Capsule())
        }
        .buttonStyle(AppleScaleButtonStyle())
    }
}

/// 次级描边胶囊按钮 (透明/白底 + 1pt #0066CC 边框)
struct AppleSecondaryPillButton: View {
    let title: String
    var systemImage: String? = nil
    var fillColor: Color = DS.Palette.canvas
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Spacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .regular))
                }
                Text(title)
                    .font(DS.TypeFont.body)
                    .tracking(-0.374)
            }
            .foregroundStyle(DS.Palette.primary)
            .padding(.horizontal, 22)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .background(fillColor)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(DS.Palette.primary, lineWidth: 1)
            )
        }
        .buttonStyle(AppleScaleButtonStyle())
    }
}

/// 选项胶囊（#FFFFFF 填充，选中态 2pt #0071E3 边框，未选中 1pt #E0E0E0）
struct AppleOptionChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(DS.TypeFont.caption)
                .tracking(-0.224)
                .foregroundStyle(DS.Palette.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(DS.Palette.canvas)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            isSelected ? DS.Palette.primaryFocus : DS.Palette.hairline,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(AppleScaleButtonStyle())
    }
}

/// 44x44 圆形图标控制钮
struct AppleCircularIconButton: View {
    let systemImage: String
    var foreground: Color = DS.Palette.ink
    var background: Color = DS.Palette.chipTranslucent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(foreground)
                .frame(width: 44, height: 44)
                .background(background)
                .clipShape(Circle())
        }
        .buttonStyle(AppleScaleButtonStyle())
    }
}

/// DESIGN.md Utility Card: 纯白底、18pt 圆角、1pt #E0E0E0 细边框、无任何投影
struct AppleUtilityCardModifier: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.Palette.canvas)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.lg)
                    .stroke(DS.Palette.hairline, lineWidth: 1)
            )
    }
}

/// 全设计系统唯一允许的投影，仅用于展示照片本体
struct ApplePhotoShadowModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .shadow(color: Color.black.opacity(0.22), radius: 15, x: 1.5, y: 2.5)
    }
}

extension View {
    func appleUtilityCard(padding: CGFloat = DS.Spacing.lg) -> some View {
        modifier(AppleUtilityCardModifier(padding: padding))
    }

    func applePhotoShadow() -> some View {
        modifier(ApplePhotoShadowModifier())
    }
}
