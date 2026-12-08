import Foundation
import PokeBattleKit
@testable import PokedexUI

/// Small builders for battle values, shared by the tests.
enum Fixtures {
    /// Neutral everywhere except Fire, which is super effective on Grass.
    static let typeChart = TypeChart(attackers: [
        "fire": TypeMatchup(doubleDamageTo: ["grass"], halfDamageTo: ["water"], noDamageTo: []),
    ])

    /// A damaging move that always hits, decoded from PokeAPI's JSON like
    /// the real catalogue.
    static func move(_ name: String, power: Int = 40, type: String = "normal") -> Move {
        let json = """
        {"name":"\(name)","power":\(power),"accuracy":100,"pp":35,"priority":0,
         "damage_class":{"name":"physical"},"type":{"name":"\(type)"},"meta":null,
         "stat_changes":[],"effect_chance":null,"target":{"name":"selected-pokemon"}}
        """
        let response = try! JSONDecoder.pokeAPI().decode(PokeAPIMove.self, from: Data(json.utf8))
        return Move(pokeAPI: response)
    }

    static func combatant(_ name: String, types: [String] = ["normal"], moves: [Move] = []) -> Combatant {
        Combatant(pokemon: TestPokemon(name: name, typeNames: types), moves: moves.map { MoveSnapshot(from: $0) })
    }

    static func state(
        player: Combatant = combatant("Eevee"),
        opponent: Combatant = combatant("Pidgey"),
        playerBag: BattleBag = .empty,
        opponentBag: BattleBag = .empty,
        wild: WildEncounter? = nil
    ) -> BattleState {
        BattleState(player: player, opponent: opponent, playerBag: playerBag, opponentBag: opponentBag, wild: wild)
    }
}

/// A Pokémon with even base stats, easy to catch.
struct TestPokemon: PokemonData {
    var id = 1
    var name: String
    var frontSprite = ""
    var backSprite: String? = nil
    var typeNames: [String] = ["normal"]
    var captureRate: Int? = 255
    var statLookup: [String: Int] = [
        "hp": 80, "attack": 80, "defense": 80,
        "special-attack": 80, "special-defense": 80, "speed": 80,
    ]
}

/// A loaded catalogue with fixed contents.
struct StubCatalog: BattleCatalog {
    var typeChart: TypeChart? = Fixtures.typeChart
    var allMoves: [Move] = []

    func move(named name: String) -> Move? {
        allMoves.first { $0.name == name }
    }

    func load() async throws {}
}
