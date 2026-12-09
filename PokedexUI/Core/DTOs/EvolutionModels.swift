import Foundation
import PokeBattleKit
import SwiftData

/// Root of a recursive evolution tree from `/evolution-chain/{id}`.
/// `Codable` (not just `Decodable`) so `EvolutionService` can re-encode a
/// fetched chain for storage in `EvolutionChainEntity`.
struct EvolutionChain: Codable, Sendable {
    let chain: EvolutionLink
}

/// SwiftData-backed cache of one evolution chain response, stored as the
/// snake_case JSON `payload` and decoded on demand by `EvolutionService`.
@Model
final class EvolutionChainEntity {
    @Attribute(.unique) var chainId: String
    var payload: Data

    init(chainId: String, payload: Data) {
        self.chainId = chainId
        self.payload = payload
    }
}

/// Sendable snapshot of one freshly fetched chain. Crosses actor boundaries;
/// `PokedexStore.storeChains` turns it into an `EvolutionChainEntity` on
/// its own context.
struct EvolutionChainPayload: Sendable {
    let chainId: String
    let payload: Data
}

/// One node in the evolution tree pointing at a species with trigger details.
struct EvolutionLink: Codable, Sendable {
    let species: SpeciesRef
    let evolvesTo: [EvolutionLink]
    let evolutionDetails: [EvolutionDetail]
}

/// Trigger metadata for an evolution edge (level, item, friendship, etc.).
struct EvolutionDetail: Codable, Sendable {
    let minLevel: Int?
    let trigger: SpeciesRef?
    let item: SpeciesRef?
    let heldItem: SpeciesRef?
    let timeOfDay: String?
    let minHappiness: Int?

    /// Display-ready trigger label, e.g. "Lv 16", "Thunder Stone", "Friendship".
    var triggerLabel: String? {
        if let level = minLevel {
            return Localized("evolution.level", level)
        }
        if let item = item?.name {
            return item.pretty
        }
        if let trigger = trigger?.name, trigger != "level-up" {
            return trigger.pretty
        }
        if (minHappiness ?? 0) > 0 {
            return Localized("evolution.friendship")
        }
        return nil
    }
}

/// Name + URL reference to a species with a parsed id from the URL path.
struct SpeciesRef: Codable, Sendable, Hashable {
    let name: String
    let url: String?

    /// Display-ready name, e.g. "Pikachu".
    var displayName: String { name.capitalized }

    var id: Int? {
        guard let url, let last = URL(string: url)?
            .pathComponents.last(where: { !$0.isEmpty && $0 != "/" }),
              let n = Int(last)
        else { return nil }
        return n
    }
}

extension EvolutionChain {
    struct Stage: Identifiable, Sendable {
        let species: SpeciesRef
        let trigger: EvolutionDetail?
        var id: String { species.name }
    }

    /// Linear stages for display, following only the first branch at each
    /// node. Branching families (e.g. Eevee) therefore show one path.
    var stages: [Stage] {
        var out: [Stage] = [Stage(species: chain.species, trigger: nil)]
        var node = chain
        while let next = node.evolvesTo.first {
            out.append(Stage(species: next.species, trigger: next.evolutionDetails.first))
            node = next
        }
        return out
    }
}

extension EvolutionChain {
    /// Where the species named `speciesName` stands in this chain, for the
    /// level it's met at in the wild; `nil` if the chain doesn't have it.
    /// Every branch is searched, so Eevee's forms are found too.
    func wildStage(of speciesName: String) -> WildLevel.Stage? {
        chain.wildStage(of: speciesName, isFirst: true, previousLevel: nil)
    }
}

extension EvolutionChain {
    /// The evolutions the species named `speciesName` takes by levelling
    /// up, each with the level it takes. Empty if it evolves no further by
    /// level, or the chain doesn't have it.
    func levelEvolutions(of speciesName: String) -> [LevelEvolution] {
        guard let link = chain.link(named: speciesName) else { return [] }
        return link.evolvesTo.compactMap { next in
            next.evolutionLevel.map { LevelEvolution(species: next.species.name, minLevel: $0) }
        }
    }

    /// The Pokédex id of the species named `speciesName` in this chain.
    func speciesID(named speciesName: String) -> Int? {
        chain.link(named: speciesName)?.species.id
    }
}

private extension EvolutionLink {
    /// This link or the one below it for the species named `speciesName`.
    func link(named speciesName: String) -> EvolutionLink? {
        if species.name == speciesName { return self }
        for next in evolvesTo {
            if let found = next.link(named: speciesName) { return found }
        }
        return nil
    }

    /// The level this stage is reached at by levelling up, if it is.
    var evolutionLevel: Int? {
        evolutionDetails.first { $0.trigger?.name == "level-up" && $0.minLevel != nil }?.minLevel
    }

    func wildStage(of speciesName: String, isFirst: Bool, previousLevel: Int?) -> WildLevel.Stage? {
        if species.name == speciesName {
            if isFirst { return evolvesTo.isEmpty ? .noLine : .firstOfLine }
            if let evolutionLevel { return .evolvesAt(level: evolutionLevel) }
            return .evolvesOtherwise(previousLevel: previousLevel)
        }
        for next in evolvesTo {
            if let stage = next.wildStage(of: speciesName, isFirst: false, previousLevel: evolutionLevel) {
                return stage
            }
        }
        return nil
    }
}
