import SwiftUI
import PokeBattleKit

/// The move screen before a battle, shared by wild battles and Versus: a
/// caller-provided header (who's battling), the move picker grid, and a
/// caller-provided bottom bar (Start, Ready) once the moves are picked.
struct MoveLoadoutView<Header: View, BottomBar: View>: View {
    let moveSelection: MoveSelection
    var opponentTypes: [String] = []
    var typeChart: TypeChart?
    var isDisabled: Bool = false
    /// The chip shown while the recommended moves are selected.
    var recommendationTitle: LocalizedStringKey = "loadout.recommended"
    @ViewBuilder let header: () -> Header
    @ViewBuilder let bottomBar: () -> BottomBar

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                header()
                MovePickerGrid(
                    moveSelection: moveSelection,
                    opponentTypes: opponentTypes,
                    typeChart: typeChart,
                    recommendationTitle: recommendationTitle
                )
            }
        }
        .scrollIndicators(.hidden)
        .disabled(isDisabled)
        .opacity(isDisabled ? Opacity.disabled : 1)
        .animation(DesignKit.Animation.Primitive.easeInOut20, value: isDisabled)
        .safeAreaBar(edge: .bottom) {
            if moveSelection.isFull {
                bottomBar().transition(.move(edge: .bottom).combined(with: .blurReplace))
            }
        }
        .animation(DesignKit.Animation.Primitive.snappy20, value: moveSelection.isFull)
    }
}
