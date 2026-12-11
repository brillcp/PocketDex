#if DEBUG
import SwiftUI
import SwiftData
import PokeBattleKit

/// Sample data for SwiftUI previews: an in-memory store with a few
/// species, a catalogue with their moves, and battle rewards built from
/// them. Debug builds only.
@MainActor
enum PreviewSamples {
    static let container = AppContainer.makeModelContainer(inMemory: true)
    static var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }

    static let charmander = species(
        id: 4, name: "charmander", types: ["fire"],
        learnset: [("scratch", 1), ("growl", 1), ("ember", 4), ("smokescreen", 8), ("dragon-breath", 12)]
    )
    static let charmeleon = species(
        id: 5, name: "charmeleon", types: ["fire"],
        learnset: [("scratch", 1), ("growl", 1), ("ember", 1), ("smokescreen", 1), ("fire-fang", 1), ("dragon-breath", 12)]
    )
    static let pidgey = species(id: 16, name: "pidgey", types: ["normal", "flying"], baseExperience: 50)

    static let catalog = PreviewCatalog(moves: [
        move("scratch", power: 40, type: "normal"),
        move("growl", power: nil, type: "normal"),
        move("ember", power: 40, type: "fire"),
        move("smokescreen", power: nil, type: "normal"),
        move("dragon-breath", power: 60, type: "dragon"),
        move("fire-fang", power: 65, type: "fire"),
    ])

    /// A level 5 Charmander's reward for beating a Pidgey: with a level-up,
    /// it grows from 5 to 9, learns Smokescreen and can evolve into
    /// Charmeleon (which teaches it Fire Fang); without one, it gains a
    /// little experience. The wallet holds $3000 plus the prize, as after a
    /// real win. With a `drop`, it's a win in which the Pidgey dropped that
    /// item into the bag.
    static func reward(levelUp: Bool = true, drop: String? = nil) -> BattleReward {
        let money = levelUp || drop != nil ? 100 : 0
        let wallet = BagStore(modelContext: container.mainContext)
        if wallet.money == 0 { wallet.earn(StartingKit.money) }
        wallet.earn(money)
        if let drop {
            wallet.add(drop, count: 1)
            container.mainContext.insert(ItemDetail(
                id: 9_001,
                name: drop,
                sprites: ItemSprite(default: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/\(drop).png"),
                category: APIItem(name: "medicine", url: ""),
                effect: []
            ))
        }
        let pokemon = OwnedPokemon(species: charmander, level: 5)
        container.mainContext.insert(pokemon)
        let before = pokemon.progress
        let experience = levelUp ? 300 : 40
        let growth = pokemon.gain(experience, learnset: charmander.learnset)
        return BattleReward(
            pokemon: pokemon,
            species: charmander,
            experience: experience,
            before: before,
            after: pokemon.progress,
            newMoves: growth?.newMoves ?? [],
            evolution: levelUp ? charmeleon : nil,
            money: money,
            drop: drop
        )
    }
}

// MARK: - Private functions
private extension PreviewSamples {
    static func species(
        id: Int,
        name: String,
        types: [String],
        baseExperience: Int = 62,
        learnset: [(String, Int)] = []
    ) -> Pokemon {
        let stats = ["hp": 39, "attack": 52, "defense": 43, "special-attack": 60, "special-defense": 50, "speed": 65]
        let pokemon = Pokemon(
            id: id,
            name: name,
            weight: 85,
            height: 6,
            cries: Cries(latest: nil),
            sprite: Sprite(front: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/\(id).png", back: nil),
            abilities: [],
            moveNames: learnset.map(\.0),
            types: types.map { Type(type: APIItem(name: $0, url: "")) },
            stats: stats.map { Stat(baseStat: $0.value, stat: APIItem(name: $0.key, url: "")) },
            captureRate: 45,
            baseExperience: baseExperience,
            growthRateName: "medium-slow",
            learnset: Learnset(learnset.map { Learnset.Entry(move: $0.0, level: $0.1) })
        )
        container.mainContext.insert(pokemon)
        return pokemon
    }

    /// A move decoded from PokeAPI's JSON, like the real catalogue.
    static func move(_ name: String, power: Int?, type: String) -> Move {
        let json = """
        {"name":"\(name)","power":\(power.map(String.init) ?? "null"),"accuracy":100,"pp":25,"priority":0,
         "damage_class":{"name":"\(power == nil ? "status" : "special")"},"type":{"name":"\(type)"},"meta":null,
         "stat_changes":[],"effect_chance":null,"target":{"name":"selected-pokemon"}}
        """
        // A preview's own sample: a typo here should stop the preview.
        let response = try! JSONDecoder.pokeAPI().decode(PokeAPIMove.self, from: Data(json.utf8))
        return Move(pokeAPI: response)
    }
}

/// A loaded battle catalogue holding `moves`, for previews.
struct PreviewCatalog: BattleCatalog {
    let moves: [Move]

    var typeChart: TypeChart? { TypeChart(attackers: [:]) }
    var allMoves: [Move] { moves }

    func move(named name: String) -> Move? {
        moves.first { $0.name == name }
    }

    func load() async throws {}
}
#endif
