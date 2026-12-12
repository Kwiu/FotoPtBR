import SwiftUI

/// 用于逐词点击卡片的自适应换行流式布局
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth, currentX > 0 {
                maxLineWidth = max(maxLineWidth, max(0, currentX - spacing))
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        maxLineWidth = max(maxLineWidth, max(0, currentX - spacing))
        let finalWidth: CGFloat
        if let proposedWidth = proposal.width, proposedWidth.isFinite {
            finalWidth = proposedWidth
        } else {
            finalWidth = maxLineWidth
        }

        return CGSize(width: finalWidth, height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX, currentX > bounds.minX {
                currentX = bounds.minX
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// 遵循 DESIGN.md (Pearl Capsule + Action Blue) 的巴西葡萄牙语双速发音控件
struct PtBrAudioButtons: View {
    let text: String
    let keyPrefix: String
    var compact: Bool = false

    @EnvironmentObject private var speechService: SpeechService

    private var normalKey: String { "\(keyPrefix)_normal" }
    private var slowKey: String { "\(keyPrefix)_slow" }

    var body: some View {
        HStack(spacing: DS.Spacing.xs) {
            pearlAudioButton(
                title: "发音",
                icon: speechService.speakingUtteranceKey == normalKey ? "stop.fill" : "speaker.wave.2",
                isActive: speechService.speakingUtteranceKey == normalKey
            ) {
                speechService.speak(text, slow: false, key: normalKey)
            }

            pearlAudioButton(
                title: "慢速",
                icon: speechService.speakingUtteranceKey == slowKey ? "stop.fill" : "tortoise",
                isActive: speechService.speakingUtteranceKey == slowKey
            ) {
                speechService.speak(text, slow: true, key: slowKey)
            }
        }
    }

    private func pearlAudioButton(
        title: String,
        icon: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: compact ? 12 : 13, weight: .regular))
                Text(title)
                    .font(DS.TypeFont.caption)
                    .tracking(-0.224)
            }
            .foregroundStyle(isActive ? DS.Palette.canvas : DS.Palette.inkMuted80)
            .padding(.horizontal, compact ? 12 : 14)
            .padding(.vertical, compact ? 7 : 8)
            .background(isActive ? DS.Palette.primary : DS.Palette.pearl)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: DS.Radius.md)
                    .stroke(isActive ? DS.Palette.primary : DS.Palette.dividerSoft, lineWidth: isActive ? 1 : 2)
            )
        }
        .buttonStyle(AppleScaleButtonStyle())
    }
}
