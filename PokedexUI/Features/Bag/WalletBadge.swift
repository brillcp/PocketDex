import SwiftUI

/// The player's money, for a toolbar: "$3000", rolling to each new amount.
struct WalletBadge: View {
    @WalletMoney private var money: Int

    var body: some View {
        MoneyBadge(money: money)
    }
}

/// An amount of money as the toolbar shows it, rolling to each new amount:
/// the wallet (`WalletBadge`), or a balance a screen counts up itself.
struct MoneyBadge: View {
    let money: Int

    var body: some View {
        Text("money.amount \(money.pixelFormatted)")
            .font(.pixel12)
            .monospacedDigit()
            .foregroundStyle(.yellow)
            .contentTransition(.numericText(value: Double(money)))
            .animation(DesignKit.Animation.Primitive.easeInOut20, value: money)
            .fixedSize()
            .accessibilityLabel(Text("money.label \(money)"))
    }
}

/// The wallet in a toolbar, as plain yellow text: without the glass
/// bubble of a button, so it doesn't read as one or merge with the buttons
/// beside it.
struct WalletToolbarItem: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            WalletBadge()
        }
        .sharedBackgroundVisibility(.hidden)
    }
}
