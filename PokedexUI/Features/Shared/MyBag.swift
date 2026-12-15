import SwiftUI

/// "My bag" title and symbol, shared by the My team toolbar button, the
/// buy buttons, the bag screen and sheets, and the battle's bag.
enum MyBag {
    static var title: LocalizedStringKey { "myBag.title" }
    static let icon = DesignKit.Icon.bag
}
