import SwiftUI

/// Single-shot floating label that rises and fades on appear: damage in
/// battle ("-42"), a bag count change ("+1"). Give it a fresh `.id` to
/// replay it.
struct FloatingValuePopup: View {
    @State private var verticalOffset: CGFloat = 0
    @State private var opacity: Double = 0

    let text: String
    let color: Color
    var style: Style = .damage

    var body: some View {
        Text(text)
            .font(.pixel14)
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
            .offset(y: style.startOffset + verticalOffset)
            .opacity(opacity)
            .onAppear(perform: animate)
    }
}

extension FloatingValuePopup {
    /// Where the label starts, how far it rises and how fast.
    enum Style {
        /// Battle damage: starts a little below the sprite's top and rises
        /// slowly.
        case damage
        /// A count change: starts on the label it's attached to and rises
        /// quickly.
        case counter

        var startOffset: CGFloat {
            switch self {
            case .damage: DesignKit.Spacing.Primitive.s24
            case .counter: 0
            }
        }

        var rise: CGFloat {
            switch self {
            case .damage: 48
            case .counter: 28
            }
        }

        var animation: Animation {
            switch self {
            case .damage: DesignKit.Animation.Primitive.easeOut120
            case .counter: DesignKit.Animation.Primitive.easeOut50
            }
        }

        /// A bit longer than the animation: when a stacked popup can go.
        var lifetime: Duration {
            switch self {
            case .damage: .milliseconds(1300)
            case .counter: .milliseconds(600)
            }
        }
    }
}

// MARK: - Private
private extension FloatingValuePopup {
    func animate() {
        verticalOffset = 0
        opacity = 1
        withAnimation(style.animation) {
            verticalOffset = -style.rise
            opacity = 0
        }
    }
}

/// One floating label in a `FloatingValuePopups` stack.
struct FloatingPopup: Identifiable, Hashable {
    let id = UUID()
    let text: String
    let color: Color
}

/// The floating labels showing at one spot. `show(_:color:)` adds one and
/// takes it away once it has faded, so a view only holds the stack as
/// `@State` and draws `popups` with `FloatingValuePopups`.
@MainActor
@Observable
final class FloatingPopupStack {
    private let style: FloatingValuePopup.Style

    private(set) var popups: [FloatingPopup] = []
    /// How many have been shown, for a haptic tick on each.
    private(set) var shownCount = 0

    init(style: FloatingValuePopup.Style = .counter) {
        self.style = style
    }
}

// MARK: - Public functions
extension FloatingPopupStack {
    /// Floats `text` in `color`, gone once it has faded.
    func show(_ text: String, color: Color) {
        let popup = FloatingPopup(text: text, color: color)
        popups.append(popup)
        shownCount += 1
        Task {
            try? await Task.sleep(for: style.lifetime)
            popups.removeAll { $0.id == popup.id }
        }
    }
}

/// Any number of `FloatingValuePopup`s at once, so taps in quick
/// succession each get their own label instead of restarting one.
struct FloatingValuePopups: View {
    let popups: [FloatingPopup]
    var style: FloatingValuePopup.Style = .counter

    var body: some View {
        ZStack {
            ForEach(popups, content: popup)
        }
    }
}

// MARK: - Private
private extension FloatingValuePopups {
    func popup(_ popup: FloatingPopup) -> some View {
        FloatingValuePopup(text: popup.text, color: popup.color, style: style)
    }
}
