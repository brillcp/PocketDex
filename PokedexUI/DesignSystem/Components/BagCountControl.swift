import SwiftUI
import SwiftData

/// Round minus and plus around how many of an item are in "My bag", with
/// a floating "-1" or "+1" for each tap. Reads the bag live; the count
/// rolls to its new value.
struct BagCountControl: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var bag: [BagItem]
    @State private var popups: [FloatingPopup] = []

    let itemName: String

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s12) {
            Button(action: remove) {
                roundIcon("minus")
            }

            Text("battle.bag.count \(count)")
                .font(.pixel12)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.numericText(value: Double(count)))
                .animation(DesignKit.Animation.Primitive.easeInOut20, value: count)
                .overlay {
                    FloatingValuePopups(popups: popups)
                }

            Button(action: add) {
                roundIcon("plus")
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(trigger: count) { old, new in
            new > old ? .increase : .decrease
        }
    }
}

// MARK: - Private
private extension BagCountControl {
    var count: Int {
        bag.first { $0.itemName == itemName }?.quantity ?? 0
    }

    var trainer: TrainerStore {
        TrainerStore(modelContext: modelContext)
    }

    func roundIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .bold))
            .frame(width: DesignKit.Spacing.Primitive.s24, height: DesignKit.Spacing.Primitive.s24)
            .background(.quinary, in: .circle)
            .contentShape(.circle)
    }

    func add() {
        trainer.addToBag(itemName)
        show(FloatingPopup(text: "+1", color: .green))
    }

    func remove() {
        show(FloatingPopup(text: "-1", color: Color.pokedexRed))
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            trainer.removeFromBag(itemName)
        }
    }

    func show(_ popup: FloatingPopup) {
        popups.append(popup)
        Task {
            try? await Task.sleep(for: FloatingValuePopup.Style.counter.lifetime)
            popups.removeAll { $0.id == popup.id }
        }
    }
}
