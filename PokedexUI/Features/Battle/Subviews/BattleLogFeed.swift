import SwiftUI

/// Scrollable battle log pinned to the latest event, with a fade/shrink
/// effect on the top row so the player can scroll back through history.
struct BattleLogFeed: View {
    let log: [BattleLogEntry]

    var body: some View {
        // Captured as values: the `visualEffect` closure runs off the main actor.
        let fadeDistance = Layout.fadeDistance
        let minScale = Layout.minScale
        let shouldHaveVisualEffect = log.count >= Layout.lineCount
        // Bottom-anchored, so new entries keep the latest line in view
        // without a ScrollViewReader.
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Layout.lineSpacing) {
                ForEach(log) { entry in
                    Text(entry.attributed)
                        .font(.pixel12)
                        .lineLimit(2)
                        .truncationMode(.tail)
                        .frame(height: Layout.lineHeight, alignment: .leading)
                        .visualEffect { content, proxy in
                            let frame = proxy.frame(in: .scrollView(axis: .vertical))
                            let progress = max(0, min(1, frame.minY / fadeDistance))
                            let scale = minScale + (1 - minScale) * progress
                            return content
                                .opacity(shouldHaveVisualEffect ? progress : 1)
                                .scaleEffect(shouldHaveVisualEffect ? scale : 1, anchor: .top)
                        }
                }
            }
            .padding(.vertical, DesignKit.Spacing.Primitive.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(height: Layout.visibleHeight)
        .defaultScrollAnchor(.bottom)
        .animation(DesignKit.Animation.Primitive.easeOut, value: log.count)
    }
}

/// Fixed metrics for the feed. Every row has the same height, so the
/// visible window is exactly `lineCount` lines and the log area doesn't
/// resize as entries arrive.
private enum Layout {
    static let lineCount = 6
    static let lineHeight: CGFloat = 16
    static let lineSpacing: CGFloat = DesignKit.Spacing.Primitive.s4
    static let fadeDistance: CGFloat = 22
    static let minScale: CGFloat = 0.95

    static var visibleHeight: CGFloat {
        lineHeight * CGFloat(lineCount) + lineSpacing * CGFloat(lineCount + 1)
    }
}
