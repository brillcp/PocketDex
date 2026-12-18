import SwiftUI

/// The evolution offer while it stands ("Not now" and "Evolve"), otherwise
/// Done; nothing while it evolves.
struct ResultsButtons: View {
    let viewModel: BattleResultsViewModel
    /// Leaves the results and the battle.
    let onClose: () -> Void

    var body: some View {
        Group {
            if let target = viewModel.evolutionOffer {
                VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                    Text("results.canEvolve \(viewModel.species.name.capitalized) \(target.name.capitalized)")
                        .font(.pixel14)
                        .lineSpacing(DesignKit.Spacing.Primitive.s12)
                        .multilineTextAlignment(.center)
                    HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                        SecondaryCapsuleButton(
                            icon: DesignKit.Icon.decline,
                            title: "results.notNow",
                            color: .white,
                            fillsWidth: true,
                            height: PrimaryCapsuleButton.height,
                            action: declineEvolution
                        )
                        PrimaryCapsuleButton(icon: DesignKit.Icon.evolve, title: "results.evolve", action: evolve)
                    }
                    .transition(DesignKit.Animation.Transition.riseIn)
                }
            } else if viewModel.phase != .evolving {
                SecondaryCapsuleButton(icon: DesignKit.Icon.done, title: "results.done", color: .white, action: onClose)
                    .transition(DesignKit.Animation.Transition.riseIn)
            }
        }
        .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
        .padding(.bottom, DesignKit.Spacing.Primitive.s8)
    }
}

// MARK: - Private
private extension ResultsButtons {
    func evolve() {
        Task { await viewModel.evolve() }
    }

    /// The offer bounces out and Done comes in.
    func declineEvolution() {
        withAnimation(DesignKit.Animation.Primitive.bouncy35) {
            viewModel.declineEvolution()
        }
    }
}
