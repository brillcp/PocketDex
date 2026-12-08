import SwiftUI
import SwiftData

/// "+ bag" button that adds one of an item to "My bag", with a floating
/// "+1" for each tap.
struct AddToBagButton: View {
    @Environment(\.modelContext) private var modelContext
    @State private var addTick = 0
    @State private var popups: [FloatingPopup] = []

    let itemName: String

    var body: some View {
        SecondaryCapsuleButton(icon: "plus", title: "\(Image(systemName: MyBag.icon))", color: .white, action: add)
            .overlay(alignment: .top) {
                FloatingValuePopups(popups: popups)
            }
            .sensoryFeedback(.increase, trigger: addTick)
    }
}

// MARK: - Private
private extension AddToBagButton {
    func add() {
        TrainerStore(modelContext: modelContext).addToBag(itemName)
        addTick += 1
        show(FloatingPopup(text: "+1", color: .green))
    }

    func show(_ popup: FloatingPopup) {
        popups.append(popup)
        Task {
            try? await Task.sleep(for: FloatingValuePopup.Style.counter.lifetime)
            popups.removeAll { $0.id == popup.id }
        }
    }
}
