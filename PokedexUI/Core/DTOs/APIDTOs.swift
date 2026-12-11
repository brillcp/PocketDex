import PokeBattleKit

/// Sendable decoding payloads for PokeAPI responses. These are what cross
/// from the network into `PokedexStore`; the `@Model` classes are built
/// from them on the store's background context.
///
/// Property names mirror the JSON in camelCase; `JSONDecoder.pokeAPI()`
/// maps PokeAPI's snake_case keys, so no `CodingKeys` are needed.

/// Generic `{ name, url }` reference used across PokeAPI payloads.
struct APIRef: Decodable, Sendable, Hashable {
    let name: String
    let url: String
}

/// Paginated PokeAPI list envelope containing `{ count, results }`.
struct APIListResponse: Decodable, Sendable {
    let count: Int?
    let results: [APIRef]
}

/// `/pokemon/{id}` detail payload.
struct PokemonDTO: Decodable, Sendable {
    struct Sprites: Decodable, Sendable {
        let frontDefault: String
        let backDefault: String?
    }

    struct Cries: Decodable, Sendable {
        let latest: String?
    }

    struct AbilitySlot: Decodable, Sendable {
        let ability: APIRef
    }

    struct TypeSlot: Decodable, Sendable {
        let type: APIRef
    }

    struct MoveSlot: Decodable, Sendable {
        /// How a move is learned in one game: by level, TM, tutor, breeding.
        struct VersionGroupDetail: Decodable, Sendable {
            let levelLearnedAt: Int
            let moveLearnMethod: APIRef
        }

        let move: APIRef
        /// One entry per game that teaches the move.
        let versionGroupDetails: [VersionGroupDetail]
    }

    struct BaseStat: Decodable, Sendable {
        let baseStat: Int
        let stat: APIRef
    }

    /// An item a wild one can be holding, with its chance per game.
    struct HeldItemSlot: Decodable, Sendable {
        struct VersionDetail: Decodable, Sendable {
            /// The chance it's held, in percent.
            let rarity: Int
        }

        let item: APIRef
        /// One entry per game, oldest first.
        let versionDetails: [VersionDetail]
    }

    let id: Int
    /// Raw API name (lowercase, e.g. "mr-mime"); capitalized when the
    /// `Pokemon` row is built.
    let name: String
    /// Experience a win against it is worth; `nil` for some forms.
    let baseExperience: Int?
    let weight: Int
    let height: Int
    let cries: Cries
    let sprites: Sprites
    let abilities: [AbilitySlot]
    let moves: [MoveSlot]
    let types: [TypeSlot]
    let stats: [BaseStat]
    /// `nil` in payloads that leave it out.
    let heldItems: [HeldItemSlot]?

    /// The items it can be holding, each at its chance in the newest game
    /// that lists it.
    var heldItemChances: [HeldItem] {
        (heldItems ?? []).compactMap { slot in
            slot.versionDetails.last.map { HeldItem(name: slot.item.name, rarity: $0.rarity) }
        }
    }

    /// The moves learned by level in any game, merged by PokeBattleKit's
    /// `Learnset`: each once, at the lowest level any game lists.
    var learnset: Learnset {
        Learnset(moves.flatMap { slot in
            slot.versionGroupDetails
                .filter { $0.moveLearnMethod.name == "level-up" }
                .map { Learnset.Entry(move: slot.move.name, level: $0.levelLearnedAt) }
        })
    }
}

/// `/item/{id}` detail payload.
struct ItemDetailDTO: Decodable, Sendable {
    struct Sprites: Decodable, Sendable {
        let `default`: String?
    }

    struct EffectEntry: Decodable, Sendable {
        let shortEffect: String
        let language: APIRef
    }

    /// What the item costs in one game; either price may be missing.
    struct Price: Decodable, Sendable {
        let purchasePrice: Int?
        let sellPrice: Int?
        let versionGroup: APIRef
    }

    let id: Int
    let name: String
    /// Its price in each game. PokeAPI is still filling these in, so most
    /// items have none yet.
    let prices: [Price]?
    let sprites: Sprites?
    let category: APIRef
    let effectEntries: [EffectEntry]

    /// English effect texts. PokeAPI ships one entry per language, and a
    /// SwiftData to-many relationship doesn't keep order, so only English is
    /// persisted. Falls back to every entry if an item has no English text.
    /// What it costs to buy in Scarlet and Violet, or failing that in the
    /// latest game PokeAPI lists a price for; `nil` without one.
    var purchasePrice: Int? {
        let bought = (prices ?? []).filter { ($0.purchasePrice ?? 0) > 0 }
        let current = bought.first { $0.versionGroup.name == "scarlet-violet" } ?? bought.last
        return current?.purchasePrice
    }

    var englishEffects: [String] {
        let english = effectEntries.filter { $0.language.name == "en" }
        return (english.isEmpty ? effectEntries : english).map(\.shortEffect)
    }
}
