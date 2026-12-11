import SwiftUI
import SwiftData

/// Root tab host: Discover (the Pokédex), My team, Gym (battles with
/// nearby players), Items and Search. The pokedex view
/// model is hoisted here so its grid + sort state survives tab switches,
/// and the multiplayer lobby's so it (with its handshake) is built once
/// rather than on every tab switch; the other tabs build theirs inline.
///
/// Search follows the iOS 26 pattern: a `.search` role tab with the system
/// title and symbol and `.searchTabSelection` activation, so it's a
/// separate button at the trailing edge and selecting it opens the field
/// above the keyboard. The field is owned by `SearchView` (on its
/// `NavigationStack`) rather than the `TabView`, so it never shows in the
/// other tabs' navigation bars.
///
/// The inline view models are safe to construct in `body`: each tab view
/// stores its model in `@State`, which keeps the first instance for the
/// view's lifetime and ignores the new ones built on later evaluations.
///
/// Until the player owns a Pokémon, the starter pick covers the tabs, as
/// soon as the Pokédex has loaded the three starters.
struct RootTabView: View {
    @Environment(\.viewModels) private var viewModels
    @Query private var ownedPokemon: [OwnedPokemon]
    /// Bulbasaur, Charmander and Squirtle, once imported.
    @Query(filter: Starters.predicate)
    private var starters: [Pokemon]

    @State var viewModel: PokedexViewModel
    @State var multiplayerSetup: MultiplayerSetupViewModel

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            Tab(Tabs.pokedex.title, systemImage: viewModel.grid.icon, value: Tabs.pokedex, content: pokedexTab)
            Tab(Tabs.myTeam.title, systemImage: Tabs.myTeam.icon, value: Tabs.myTeam, content: myTeamTab)
            Tab(Tabs.battle.title, systemImage: Tabs.battle.icon, value: Tabs.battle, content: battleTab)
            Tab(Tabs.items.title, systemImage: Tabs.items.icon, value: Tabs.items, content: itemsTab)
            Tab(value: Tabs.search, role: .search, content: searchTab)
        }
        .tabViewSearchActivation(.searchTabSelection)
        .fullScreenCover(isPresented: needsStarter, content: starterPick)
        .task { await viewModel.requestPokemon() }
    }
}

// MARK: - Private
private extension RootTabView {
    /// Shown while the player owns no Pokémon and the starters are in.
    var needsStarter: Binding<Bool> {
        Binding(get: { ownedPokemon.isEmpty && starters.count == Starters.ids.count }, set: { _ in })
    }

    func starterPick() -> some View {
        StarterPickView(viewModel: viewModels.starterPick())
    }

    func pokedexTab() -> some View {
        PokedexContent(viewModel: viewModel)
            .darkTabBar()
    }

    func myTeamTab() -> some View {
        MyTeamView(viewModel: viewModels.myTeam())
            .darkTabBar()
    }

    func itemsTab() -> some View {
        ItemListView(viewModel: viewModels.items())
            .darkTabBar()
    }

    func searchTab() -> some View {
        SearchView(viewModel: viewModels.search())
            .darkTabBar()
    }

    func battleTab() -> some View {
        MultiplayerSetupView(viewModel: multiplayerSetup)
            .darkTabBar()
    }
}

private extension View {
    /// The tab bar stays dark in light mode too; the content follows the
    /// system. Set per tab because the preference flows up to the
    /// `TabView` from the selected tab's content.
    func darkTabBar() -> some View {
        toolbarColorScheme(.dark, for: .tabBar)
    }
}
