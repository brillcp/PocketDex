import SwiftData
import Testing
@testable import PokedexUI

@MainActor
@Suite("Starter pick")
struct StarterPickViewModelTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    @Test("A new pick replaces the earlier one, and picking it again keeps it")
    func select() {
        let viewModel = StarterPickViewModel(store: store)
        let bulbasaur = Fixtures.pokemon(id: 1, name: "Bulbasaur", in: container.mainContext)
        let squirtle = Fixtures.pokemon(id: 7, name: "Squirtle", in: container.mainContext)
        #expect(viewModel.selected == nil)

        viewModel.select(bulbasaur)
        viewModel.select(squirtle)
        #expect(viewModel.selected?.id == 7)

        viewModel.select(squirtle)
        #expect(viewModel.selected?.id == 7)
    }

    @Test("Confirming makes the pick the first Pokémon, at level 5, and marks it caught")
    func confirm() {
        let viewModel = StarterPickViewModel(store: store)
        let charmander = Fixtures.pokemon(id: 4, name: "Charmander", growthRateName: "medium-slow", in: container.mainContext)
        viewModel.select(charmander)
        viewModel.confirm()

        let owned = store.ownedPokemon()
        #expect(owned.map(\.speciesID) == [4])
        #expect(owned.first?.level == 5)
        #expect(charmander.isCaught)
    }

    @Test("Nothing is added without a pick, or a second time")
    func onlyOnce() {
        let viewModel = StarterPickViewModel(store: store)
        viewModel.confirm()
        #expect(store.ownedPokemon().isEmpty)

        viewModel.select(Fixtures.pokemon(id: 4, name: "Charmander", in: container.mainContext))
        viewModel.confirm()
        viewModel.confirm()
        #expect(store.ownedPokemon().count == 1)
    }
}

// MARK: - Private functions

private extension StarterPickViewModelTests {
    var store: TrainerStore { TrainerStore(modelContext: container.mainContext) }
}
