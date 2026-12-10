import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("My team")
struct MyTeamTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let learnset = Learnset([
        .init(move: "scratch", level: 1), .init(move: "growl", level: 1), .init(move: "ember", level: 4),
    ])
    let catalog = StubCatalog(allMoves: [Fixtures.move("scratch"), Fixtures.move("growl"), Fixtures.move("ember", type: "fire")])

    @Test("A species can be starred and unstarred, separate from owning one")
    func favorites() {
        let store = store
        let mewtwo = Fixtures.pokemon(id: 150, name: "mewtwo", in: container.mainContext)

        #expect(species.toggleFavorite(150))
        #expect(mewtwo.isFavorite)
        #expect(store.ownedPokemon().isEmpty, "Starring doesn't own it")
        #expect(!species.toggleFavorite(150))
        #expect(!species.isFavorite(150))
    }

    @Test("A team member is built at its own level, with the moves it carries")
    func member() throws {
        let owned = store.addPokemon(charmander(), level: 5)
        let member = try #require(members.member(owned))

        #expect(member.combatant.level == 5)
        #expect(member.moves.map(\.name) == owned.carriedMoves)
        #expect(member.species.id == 4)
    }

    @Test("Opening a team member selects the moves it carries, and a change is saved")
    func carriedMoves() async throws {
        let owned = store.addPokemon(charmander(), level: 5)
        let viewModel = TeamMemberViewModel(
            member: try #require(members.member(owned)),
            store: store,
            catalog: catalog,
            movePools: MovePoolBuilder(catalog: catalog, baseForms: NoBaseForms())
        )

        await viewModel.prepare()
        #expect(viewModel.selection.selectedNames == Set(owned.carriedMoves))

        let ember = try #require(catalog.move(named: "ember"))
        viewModel.selection.toggle(ember)
        viewModel.carrySelection()

        #expect(Set(owned.carriedMoves) == ["scratch", "growl"])
    }
}

// MARK: - Private functions

private extension MyTeamTests {
    var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }
    var species: SpeciesStore { SpeciesStore(modelContext: container.mainContext) }
    var members: TeamMembers { TeamMembers(species: species, catalog: catalog, rules: .standard) }

    func charmander() -> Pokemon {
        Fixtures.pokemon(id: 4, name: "charmander", growthRateName: "medium-slow", learnset: learnset, in: container.mainContext)
    }
}
