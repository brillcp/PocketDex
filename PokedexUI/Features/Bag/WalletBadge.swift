import SwiftUI

/// The player's money, for a toolbar: "$3000", rolling to each new amount.
struct WalletBadge: View {
    @WalletMoney private var money: Int

    var body: some View {
        Text("money.amount \(money)")
            .font(.pixel12)
            .monospacedDigit()
            .foregroundStyle(.yellow)
            .contentTransition(.numericText(value: Double(money)))
            .animation(DesignKit.Animation.Primitive.easeInOut20, value: money)
            .fixedSize()
            .accessibilityLabel(Text("money.label \(money)"))
    }
}
