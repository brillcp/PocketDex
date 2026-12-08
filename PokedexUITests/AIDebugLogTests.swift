import Testing
import PokeBattleKit
@testable import PokedexUI

@Suite("AI debug log")
struct AIDebugLogTests {
    @Test("A move line shows both sides' HP and any adjustment")
    func move() {
        var attacker = Fixtures.combatant("Pikachu")
        attacker.currentHP = 0
        let defender = Fixtures.combatant("Eevee")

        let plain = AIDebugLog.line(for: .move(
            turn: 3, difficulty: .hard, attacker: attacker, defender: defender, pick: "thunderbolt", adjustedFrom: nil
        ))
        #expect(plain == "Turn 3 (hard): Pikachu 0% vs Eevee 100% -> thunderbolt")

        let adjusted = AIDebugLog.line(for: .move(
            turn: 3, difficulty: .hard, attacker: attacker, defender: defender, pick: "thunderbolt", adjustedFrom: "growl"
        ))
        #expect(adjusted == "Turn 3 (hard): Pikachu 0% vs Eevee 100% -> thunderbolt (adjusted from growl)")
    }

    @Test("An item line shows the user's HP, and its status when it has one")
    func item() throws {
        var user = Fixtures.combatant("Pidgey")
        user.currentHP = 10
        let potion = try #require(BattleItem.named("hyper-potion"))

        #expect(AIDebugLog.line(for: .item(potion, user: user, difficulty: .hard))
            == "Item (hard): Pidgey 10/\(user.maxHP) HP -> hyper-potion")

        user.status = .poison
        #expect(AIDebugLog.line(for: .item(potion, user: user, difficulty: .hard))
            == "Item (hard): Pidgey 10/\(user.maxHP) HP PSN -> hyper-potion")
    }

    @Test("A loadout line lists the moves in order")
    func loadout() {
        let line = AIDebugLog.line(for: .loadout(
            [Fixtures.move("tackle"), Fixtures.move("ember", type: "fire")],
            fighter: Fixtures.combatant("Charmander"),
            opponent: Fixtures.combatant("Bulbasaur"),
            difficulty: .fair
        ))
        #expect(line == "Loadout for Charmander vs Bulbasaur (fair): tackle, ember")
    }

    @Test("A bags line lists each bag sorted, and the limit")
    func bags() {
        let state = Fixtures.state(opponentBag: ItemStrategy.bag(for: .hard))
        #expect(AIDebugLog.line(for: .bags(state))
            == "Bags: player empty, opponent full-restore x1, hyper-potion x1, limit 3")
    }
}
