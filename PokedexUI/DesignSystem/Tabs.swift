import SwiftUI

enum Tabs: Int {
    case pokedex, items, battle, search, myTeam
}

extension Tabs {
    var title: LocalizedStringKey {
        switch self {
            case .pokedex: "tab.discover"
            case .myTeam: "tab.myTeam"
            case .items: "tab.items"
            case .battle: "tab.battle"
            case .search: "tab.search"
        }
    }

    var icon: String {
        switch self {
            case .pokedex: GridLayout.three.icon
            case .myTeam: "person.2.fill"
            case .items: "xmark.triangle.circle.square.fill"
            case .battle: "bolt.shield.fill"
            case .search: "magnifyingglass"
        }
    }
}
