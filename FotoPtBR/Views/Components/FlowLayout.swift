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

/// 统一的巴西葡萄牙语 (pt-BR) 标准/慢速发音按钮组
struct PtBrAudioButtons: View {
    let text: String
    let keyPrefix: String
    var compact: Bool = false

    @EnvironmentObject private var speechService: SpeechService

    private var normalKey: String { "\(keyPrefix)_normal" }
    private var slowKey: String { "\(keyPrefix)_slow" }

    var body: some View {
        HStack(spacing: compact ? 6 : 8) {
            Button {
                speechService.speak(text, slow: false, key: normalKey)
            } label: {
                Label(compact ? "发音" : "标准发音", systemImage: speechService.speakingUtteranceKey == normalKey ? "stop.circle.fill" : "speaker.wave.2.fill")
                    .font(compact ? .caption.weight(.medium) : .subheadline.weight(.medium))
                    .padding(.horizontal, compact ? 8 : 10)
                    .padding(.vertical, compact ? 5 : 6)
                    .background(Color.accentColor.opacity(0.14))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                speechService.speak(text, slow: true, key: slowKey)
            } label: {
                Label("慢速", systemImage: speechService.speakingUtteranceKey == slowKey ? "stop.circle.fill" : "tortoise.fill")
                    .font(compact ? .caption.weight(.medium) : .subheadline.weight(.medium))
                    .padding(.horizontal, compact ? 8 : 10)
                    .padding(.vertical, compact ? 5 : 6)
                    .background(Color.orange.opacity(0.14))
                    .foregroundStyle(Color.orange)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
