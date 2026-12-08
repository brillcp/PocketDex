import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Battle view model")
struct BattleViewModelTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let trainer = FakeTrainer()
    let tackle = Fixtures.move("tackle")

    @Test("Can't start without the type chart")
    func needsTypeChart() {
        let viewModel = viewModel(catalog: StubCatalog(typeChart: nil))
        #expect(viewModel.stage.errorMessage != nil)
        #expect(!viewModel.canAct)
    }

    @Test("Can act at the start, with no rematch yet")
    func start() {
        let viewModel = viewModel()
        #expect(viewModel.canAct)
        #expect(viewModel.canUseItem, "The bag opens to browse, even empty")
        #expect(!viewModel.canRestart)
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

    @Test("Catching the wild opponent records it and rules out a rematch")
    func catches() async throws {
        let viewModel = viewModel(playerBag: BattleBag(["master-ball": 1]), wild: WildEncounter())
        let ball = try #require(BattleItem.named("master-ball"))
        #expect(viewModel.canUseItem)

        await viewModel.perform(.item(ball))

        #expect(viewModel.stage.winner == .player)
        #expect(trainer.caught == [16])
        #expect(!viewModel.canRestart)
        #expect(!viewModel.canAct)
    }
}

// MARK: - Private functions

private extension BattleViewModelTests {
    func viewModel(
        catalog: StubCatalog = StubCatalog(),
        playerBag: BattleBag = .empty,
        wild: WildEncounter? = nil
    ) -> BattleViewModel {
        let context = container.mainContext
        return BattleViewModel(
            player: Fixtures.pokemonViewModel(id: 133, name: "eevee", in: context),
            opponent: Fixtures.pokemonViewModel(id: 16, name: "pidgey", in: context),
            playerMoves: [tackle],
            opponentMoves: [tackle],
            playerBag: playerBag,
            wild: wild,
            difficulty: .fair,
            aiService: FirstMoveChooser(),
            services: .test(catalog: catalog),
            trainer: trainer
        )
    }
}
