import SwiftUI
import SwiftData

/// The player's first Pokémon: Bulbasaur, Charmander or Squirtle, picked
/// once, the first time the app opens after the Pokédex has loaded. Shown
/// over the tabs until a starter is chosen.
///
/// The starters stand on a turntable: the one in front is full size and
/// sharp, the other two stand behind it, smaller and a little faded. Dragging
/// turns the table, and letting go settles it on the nearest starter;
/// tapping one behind turns it to the front. The starter in front is the
/// pick, so Charmander is picked from the start.
struct StarterPickView: View {
    /// Bulbasaur, Charmander and Squirtle.
    @Query(filter: #Predicate<Pokemon> { [1, 4, 7].contains($0.id) }, sort: \Pokemon.id)
    private var starters: [Pokemon]
    /// How far the table has turned, counted in starters: 1 puts
    /// Charmander in front. It counts on past the ends, so the table turns
    /// round forever in either direction.
    @State private var turn: Double = 1
    /// How far the drag in progress has moved, in points.
    @State private var dragged: CGFloat = 0
    @State private var width: CGFloat = 0

    @State var viewModel: StarterPickViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: DesignKit.Spacing.Primitive.s24) {
                Spacer()
                turntable
                nameAndTypes
                Spacer()
                Text("starter.message \(StarterPickViewModel.level)")
                    .font(.pixel14)
                    .multilineTextAlignment(.center)
                    .lineSpacing(DesignKit.Spacing.Primitive.s10)
                    .padding(.horizontal, DesignKit.Spacing.Primitive.s44)
                Spacer()
            }
            .padding(.top, DesignKit.Spacing.Primitive.s24)
            .safeAreaBar(edge: .bottom, content: continueButton)
            .applyPokedexStyling(title: "starter.title")
            .foregroundStyle(.white)
        }
        .interactiveDismissDisabled()
        .sensoryFeedback(.selection, trigger: frontIndex)
        .onChange(of: starters.count, initial: true, pickFront)
    }
}

// MARK: - Private
private extension StarterPickView {
    static let spriteSize: CGFloat = 250

    /// How far out from the middle the starters stand.
    var radius: CGFloat { width * 0.36 }

    /// How many points of drag turn the table by one starter: about half
    /// the width, so it takes a deliberate swipe to move one on.
    var pointsPerStarter: CGFloat {
        max(width * 0.5, 1)
    }

    /// The table's turn, including the drag in progress.
    var liveTurn: Double { turn - dragged / pointsPerStarter }

    var frontIndex: Int {
        let count = max(starters.count, 1)
        return (Int(liveTurn.rounded()) % count + count) % count
    }

    var front: Pokemon? {
        starters.isEmpty ? nil : starters[frontIndex]
    }

    var turntable: some View {
        ZStack {
            ForEach(Array(starters.enumerated()), id: \.element.id) { index, pokemon in
                SpriteImage(url: pokemon.frontSprite, style: .plain)
                    .frame(width: Self.spriteSize, height: Self.spriteSize)
                    .contentShape(.rect)
                    .onTapGesture { bringToFront(index) }
                    .modifier(TurntableSpot(index: index, count: starters.count, radius: radius, turn: liveTurn))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.spriteSize)
        .contentShape(.rect)
        .highPriorityGesture(turning)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .accessibilityElement()
        .accessibilityLabel(front?.name ?? "")
        .accessibilityAdjustableAction(adjust)
    }

    var turning: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged(follow)
            .onEnded(settle)
    }

    func follow(_ drag: DragGesture.Value) {
        dragged = drag.translation.width
    }

    /// Settles on the nearest starter where the drag would have coasted
    /// to, at most one starter on from where it began.
    func settle(_ drag: DragGesture.Value) {
        let coasted = (turn - drag.predictedEndTranslation.width / pointsPerStarter).rounded()
        let target = min(max(coasted, turn - 1), turn + 1)
        withAnimation(DesignKit.Animation.Primitive.spring60d75) {
            turn = target
            dragged = 0
        }
        pickFront()
    }

    /// Turns the table the short way round to bring `index` to the front,
    /// which picks it. Tapping the one in front picks it where it stands.
    func bringToFront(_ index: Int) {
        let distance = TurntableSpot.distance(of: index, from: turn, count: starters.count)
        rotate(by: distance.rounded())
    }

    func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: rotate(by: 1)
        case .decrement: rotate(by: -1)
        @unknown default: break
        }
    }

    func rotate(by steps: Double) {
        withAnimation(DesignKit.Animation.Primitive.spring60d75) {
            turn += steps
        }
        pickFront()
    }

    func pickFront() {
        guard let front else { return }
        viewModel.select(front)
    }

    @ViewBuilder
    var nameAndTypes: some View {
        if let front {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                Text(front.name)
                    .font(.pixel18)
                    .contentTransition(.numericText())
                HStack(spacing: DesignKit.Spacing.Primitive.s4) {
                    ForEach(front.types) { type in
                        Chip.type(type)
                    }
                }
                .id(front.id)
                .transition(.blurReplace)
            }
            .animation(DesignKit.Animation.Primitive.bouncy25, value: front.id)
        }
    }

    func continueButton() -> some View {
        PrimaryCapsuleButton(icon: "arrow.right", title: "starter.continue", action: viewModel.confirm)
            .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
            .padding(.bottom, DesignKit.Spacing.Primitive.s8)
    }
}

/// Stands one starter at its spot on the turntable. Straight in front it
/// is full size, sharp, on top and a little lower; going round towards the
/// back it moves out to the side and up, shrinks, softens and fades.
///
/// `@Animatable` animates the turn itself, so a settling table carries each
/// starter round the circle rather than sliding it straight across.
@Animatable
private struct TurntableSpot: ViewModifier {
    @AnimatableIgnored var index: Int
    @AnimatableIgnored var count: Int
    @AnimatableIgnored var radius: CGFloat
    var turn: Double

    /// How many starters `index` stands from the front, the short way
    /// round: negative on the left, positive on the right.
    static func distance(of index: Int, from turn: Double, count: Int) -> Double {
        guard count > 0 else { return 0 }
        let total = Double(count)
        let distance = (Double(index) - turn).truncatingRemainder(dividingBy: total)
        if distance > total / 2 { return distance - total }
        if distance < -total / 2 { return distance + total }
        return distance
    }

    func body(content: Content) -> some View {
        let angle = Self.distance(of: index, from: turn, count: count) * 2 * .pi / Double(max(count, 1))
        /// 1 straight in front, 0 straight at the back.
        let nearness = (cos(angle) + 1) / 2
        return content
            .scaleEffect(0.55 + 0.45 * nearness)
            .blur(radius: (1 - nearness) * 1.5)
            .opacity(0.4 + 0.6 * nearness)
            .offset(x: sin(angle) * radius, y: nearness * 32)
            .zIndex(nearness)
    }
}
