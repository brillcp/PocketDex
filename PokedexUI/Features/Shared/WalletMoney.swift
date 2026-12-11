import SwiftUI
import SwiftData

/// The player's money for a view, kept live: `@WalletMoney private var
/// money: Int`. Views read the money only through this; it changes only
/// through `WalletStoring` (`BagStore`).
@MainActor
@propertyWrapper
struct WalletMoney: DynamicProperty {
    @Query private var wallets: [Wallet]

    var wrappedValue: Int {
        Wallet.money(in: wallets)
    }
}
