import SwiftUI

/// "Market" title and symbol, shared by the buttons that open it (in
/// "My bag" and the Items tab) and its screen.
enum Market {
    static var title: LocalizedStringKey { "market.title" }
    static let icon = DesignKit.Icon.market
}
