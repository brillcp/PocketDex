import SwiftUI

/// The balance, with the prize money floating up as it counts in.
struct WalletSection: View {
    /// The wallet, already holding the prize money.
    @WalletMoney private var money: Int

    let sequence: BattleResultsSequence

    var body: some View {
        ResultsSection(title: "results.wallet") {
            MoneyBadge(money: sequence.balance(from: money))
                .overlay(alignment: .top) {
                    FloatingValuePopups(popups: sequence.moneyPopups.popups)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DesignKit.Spacing.Primitive.s16)
                .background(Color.cardBackground)
        }
    }
}
