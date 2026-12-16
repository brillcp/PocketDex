import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("AI driver")
struct BattleAIDriverTests {
    let moves = ["tackle", "scratch", "pound"].map { Fixtures.move($0) }

    @Test("Passes the turn number and its last picks, up to the limit")
    func history() async {
        let chooser = RotatingChooser()
        let driver = BattleAIDriver(service: chooser, historyLimit: 2)
        for _ in 0..<4 {
            _ = await nextMove(driver)
        }

        let calls = await chooser.calls
        #expect(calls.map(\.turn) == [1, 2, 3, 4])
        // Picks rotate scratch, pound, tackle, scratch.
        #expect(calls.map(\.recent) == [[], ["scratch"], ["scratch", "pound"], ["pound", "tackle"]])
    }

    @Test("Only scouts moves the player actually used")
    func scouting() async {
        let chooser = RotatingChooser()
        let driver = BattleAIDriver(service: chooser)
        driver.recordPlayerUsed("tackle", in: [.used(.player, moveName: "tackle")])
        driver.recordPlayerUsed("scratch", in: [.fullyParalyzed(.player)])
        driver.recordPlayerUsed("pound", in: [.used(.opponent, moveName: "pound")])
        _ = await nextMove(driver)

        #expect(driver.playerSeenMoves == ["tackle"])
        #expect(await chooser.calls.first?.seen == ["tackle"])
    }

    @Test("Uses an item from its bag when one helps")
    func usesItem() async {
        var opponent = Fixtures.combatant("Pidgey", moves: moves)
        opponent.currentHP = opponent.maxHP / 5
        let state = Fixtures.state(opponent: opponent, opponentBag: BattleBag(["hyper-potion": 1]))
        // The AI follows through on an item 85% of the time, so it takes
        // the item on one of a few tries.
        for _ in 0..<30 {
            let chooser = RotatingChooser()
            let driver = BattleAIDriver(service: chooser)
            let action = await driver.nextOpponentAction(in: state, opponentMoves: moves, playerMoves: [], typeChart: Fixtures.typeChart)
            guard case .item(let item, _)? = action else { continue }
            #expect(item.name == "hyper-potion")
            #expect(await chooser.calls.isEmpty)
            return
        }
        Issue.record("Never used the item")
    }

    @Test("Picks a move with nothing in its bag")
    func picksMove() async {
        let driver = BattleAIDriver(service: RotatingChooser())
        let action = await driver.nextOpponentAction(
            in: Fixtures.state(), opponentMoves: moves, playerMoves: [], typeChart: Fixtures.typeChart
        )
        guard case .move(let move)? = action else {
            Issue.record("Expected a move, got \(String(describing: action))")
            return
        }
        #expect(move.name == "scratch")
    }
}

// MARK: - Private functions

private extension BattleAIDriverTests {
    func nextMove(_ driver: BattleAIDriver) async -> Move? {
        await driver.nextOpponentMove(
            attacker: Fixtures.combatant("Pidgey"),
            defender: Fixtures.combatant("Eevee"),
            opponentMoves: moves,
            playerMoves: [],
            typeChart: Fixtures.typeChart
        )
    }
}

/// Picks `moves[turn % count]` and records what it was asked with.
private actor RotatingChooser: MoveChoosing {
    struct Call {
        let turn: Int
        let recent: [String]
        let seen: Set<String>
    }

    private(set) var calls: [Call] = []

    func chooseMove(
        attacker: Combatant,
        defender: Combatant,
        moves: [Move],
        defenderMoves: [Move],
        defenderSeenMoves: [String],
        typeChart: TypeChart,
        recentMoves: [String],
        turnNumber: Int
    ) async -> Move? {
        calls.append(Call(turn: turnNumber, recent: recentMoves, seen: Set(defenderSeenMoves)))
        return moves.isEmpty ? nil : moves[turnNumber % moves.count]
    }
}
