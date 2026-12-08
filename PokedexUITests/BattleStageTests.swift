import SwiftUI
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Battle stage")
struct BattleStageTests {
    let ember = Fixtures.move("ember", type: "fire")

    @Test("Effectiveness comes from the type chart and the opponent's types")
    func effectiveness() {
        #expect(stage().effectiveness(for: ember) == 2)
        #expect(stage(opponentTypes: ["water"]).effectiveness(for: ember) == 0.5)
        #expect(stage(catalog: StubCatalog(typeChart: nil)).effectiveness(for: ember) == nil)
    }

    @Test("Counts the items the player may still use")
    func itemUsesLeft() {
        var state = Fixtures.state()
        #expect(stage(state: state).itemUsesLeft == 3)
        state.apply(.usedItem(.player, itemName: "potion"))
        #expect(stage(state: state).itemUsesLeft == 2)
    }

    @Test("Clearing transient lines keeps the regular ones")
    func transientLines() {
        let stage = stage()
        stage.log.append(.regular(AttributedString("A wild Bulbasaur appeared!")))
        stage.showTransient(.placeholder)
        stage.showTransient(.prompt(AttributedString("Pick a move")))
        stage.clearTransientLines()

        #expect(stage.log.map(\.kind) == [.regular])
    }

    @Test("Playing a round updates the shown state, the log and the winner")
    func playsRound() async throws {
        let stage = stage()
        let hp = try #require(stage.state?.opponent.currentHP)
        await stage.play(
            [.damaged(.opponent, amount: 10, effectiveness: 1, crit: false), .ended(winner: .player)],
            syncingTo: nil
        )

        #expect(stage.state?.opponent.currentHP == hp - 10)
        #expect(stage.log.count == 2)
        #expect(stage.winner == .player)
    }

    @Test("Snaps to the authoritative state after the round")
    func syncs() async {
        var authoritative = Fixtures.state()
        authoritative.opponent.currentHP = 1
        let stage = stage()
        await stage.play([], syncingTo: authoritative)

        #expect(stage.state?.opponent.currentHP == 1)
    }

    @Test("A restart goes back to the opening state with only the entrance line")
    func restart() async {
        let initial = Fixtures.state(opponent: Fixtures.combatant("Bulbasaur", types: ["grass"]))
        let stage = stage(state: initial)
        await stage.play(
            [.damaged(.opponent, amount: 10, effectiveness: 1, crit: false), .ended(winner: .player)],
            syncingTo: nil
        )
        await stage.restart(from: initial)

        #expect(stage.winner == nil)
        #expect(stage.state?.opponent.currentHP == initial.opponent.currentHP)
        #expect(stage.log.count == 1)
    }
}

// MARK: - Private functions

private extension BattleStageTests {
    func stage(
        opponentTypes: [String] = ["grass"],
        catalog: StubCatalog = StubCatalog(),
        state: BattleState? = nil
    ) -> BattleStage {
        BattleStage(
            player: .init(id: 4, name: "Charmander", frontSprite: "", cry: nil),
            opponent: .init(id: 1, name: "Bulbasaur", frontSprite: "", cry: nil),
            moves: [ember],
            state: state ?? Fixtures.state(opponent: Fixtures.combatant("Bulbasaur", types: opponentTypes)),
            entrance: .wild,
            services: .test(catalog: catalog)
        )
    }
}
