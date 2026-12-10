import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Battle view model")
struct BattleViewModelTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let tackle = Fixtures.move("tackle")

    @Test("Can't start without the type chart")
    func needsTypeChart() {
        let viewModel = viewModel(catalog: StubCatalog(typeChart: nil))
        #expect(viewModel.stage.errorMessage != nil)
        #expect(!viewModel.canAct)
    }

    @Test("Can act at the start")
    func start() {
        let viewModel = viewModel()
        #expect(viewModel.canAct)
        #expect(viewModel.canUseItem, "The bag opens to browse, even empty")
    }

    @Test("An item that would do nothing isn't used up")
    func keepsUselessItem() async throws {
        let viewModel = viewModel(playerBag: BattleBag(["potion": 1]))
        let potion = try #require(BattleItem.named("potion"))

        await viewModel.perform(.item(potion))

        let state = try #require(viewModel.stage.state)
        #expect(state.playerBag.counts["potion"] == 1, "Full HP, so the potion fails")
        #expect(state.itemUsesLeft(for: .player) == 3)
    }

    @Test("A turn plays both sides' moves")
    func playsTurn() async throws {
        let viewModel = viewModel()
        await viewModel.perform(.move(tackle))

        let state = try #require(viewModel.stage.state)
        #expect(state.player.currentHP < state.player.maxHP)
        #expect(state.opponent.currentHP < state.opponent.maxHP)
        #expect(!viewModel.stage.log.isEmpty)
        #expect(viewModel.canAct, "Nobody fainted, so the next turn is open")
    }

    @Test("Each side fights at its own level")
    func levels() throws {
        let viewModel = viewModel(playerLevel: 5, opponentLevel: 12)
        let state = try #require(viewModel.stage.state)
        #expect(state.player.level == 5)
        #expect(state.opponent.level == 12)
        #expect(viewModel.stage.playerLevel == nil, "Not grown yet")
    }

    @Test("Nothing to continue to while the battle is on")
    func notOver() async {
        let viewModel = viewModel()
        #expect(!viewModel.canContinue)
        await viewModel.perform(.move(tackle))
        #expect(!viewModel.canContinue)
        #expect(viewModel.reward == nil)
    }

    @Test("Catching the wild opponent adds it at its level and gives the fighter experience")
    func catches() async throws {
        let viewModel = viewModel(playerBag: BattleBag(["master-ball": 1]), wild: WildEncounter(), playerLevel: 5, opponentLevel: 7)
        let ball = try #require(BattleItem.named("master-ball"))
        #expect(viewModel.canUseItem)

        await viewModel.perform(.item(ball))

        #expect(viewModel.stage.winner == .player)
        let caught = store.ownedPokemon().filter { $0.speciesID == 16 }
        #expect(caught.map(\.level) == [7])
        let reward = try #require(viewModel.reward)
        #expect(reward.experience > 0)
        #expect(reward.pokemon.speciesID == 133, "The fighter gains it, not the catch")
        #expect(reward.money == 0, "A catch pays no prize money")
        #expect(wallet.money == 0)
        #expect((viewModel.stage.playerLevel ?? 5) == reward.after.level, "The card follows a level-up")
        #expect(viewModel.canContinue)
        #expect(!viewModel.canAct)
    }
}

// MARK: - Private functions

private extension BattleViewModelTests {
    var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }
    var wallet: BagStore { BagStore(modelContext: container.mainContext) }

    func viewModel(
        catalog: StubCatalog = StubCatalog(),
        playerBag: BattleBag = .empty,
        wild: WildEncounter? = nil,
        playerLevel: Int = 50,
        opponentLevel: Int = 50
    ) -> BattleViewModel {
        let context = container.mainContext
        let eevee = Fixtures.pokemon(id: 133, name: "eevee", growthRateName: "medium", in: context)
        let pidgey = Fixtures.pokemon(id: 16, name: "pidgey", in: context)
        pidgey.baseExperience = 50
        let fighter = OwnedPokemon(species: eevee, level: playerLevel)
        context.insert(fighter)
        return BattleViewModel(
            fighter: fighter,
            player: PokemonViewModel(pokemon: eevee),
            opponent: PokemonViewModel(pokemon: pidgey),
            opponentLevel: opponentLevel,
            playerMoves: [tackle],
            opponentMoves: [tackle],
            playerBag: playerBag,
            wild: wild,
            difficulty: .fair,
            aiService: FirstMoveChooser(),
            services: .test(catalog: catalog),
            store: store,
            rewards: BattleRewards(store: store, wallet: wallet, evolutions: FixedEvolution())
        )
    }
}
