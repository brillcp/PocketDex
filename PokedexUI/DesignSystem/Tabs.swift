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
            case .myTeam: DesignKit.Icon.team
            case .items: DesignKit.Icon.items
            case .battle: DesignKit.Icon.gym
            case .search: DesignKit.Icon.search
        }
    }
}
