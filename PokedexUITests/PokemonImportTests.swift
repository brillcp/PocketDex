import Foundation
import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Pokémon import")
struct PokemonImportTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    @Test("Keeps base experience and only level-up moves, merged at their lowest level")
    func decodes() throws {
        let dto = try JSONDecoder.pokeAPI().decode(PokemonDTO.self, from: Data(Self.charmander.utf8))

        #expect(dto.baseExperience == 62)
        #expect(dto.learnset.entries == [
            Learnset.Entry(move: "scratch", level: 1),
            Learnset.Entry(move: "ember", level: 4),
        ])
    }

    @Test("A missing base experience decodes as none")
    func missingBaseExperience() throws {
        let json = Self.charmander.replacingOccurrences(of: #""base_experience":62"#, with: #""base_experience":null"#)
        let dto = try JSONDecoder.pokeAPI().decode(PokemonDTO.self, from: Data(json.utf8))
        #expect(dto.baseExperience == nil)
    }

    @Test("A stored Pokémon gives back its learnset and growth rate")
    func storesProgressData() throws {
        let learnset = Learnset([.init(move: "ember", level: 4), .init(move: "scratch", level: 1)])
        let pokemon = Pokemon(
            id: 4, name: "Charmander", weight: 85, height: 6,
            cries: Cries(latest: nil), sprite: Sprite(front: "", back: nil),
            abilities: [], moveNames: [], types: [], stats: [],
            baseExperience: 62, growthRateName: "medium-slow", learnset: learnset
        )
        container.mainContext.insert(pokemon)
        try container.mainContext.save()

        #expect(pokemon.learnset == learnset)
        #expect(pokemon.growthRate == .mediumSlow)
        #expect(pokemon.baseExperience == 62)
    }
}

private extension PokemonImportTests {
    /// A trimmed `/pokemon/4`: Ember is learned at 9 in Red and Blue and at 4
    /// in Scarlet and Violet; Solar Beam only by TM.
    static let charmander = """
    {"id":4,"name":"charmander","base_experience":62,"weight":85,"height":6,
     "cries":{"latest":null},"sprites":{"front_default":"","back_default":null},
     "abilities":[],"types":[],"stats":[],
     "moves":[
      {"move":{"name":"ember","url":""},"version_group_details":[
        {"level_learned_at":9,"move_learn_method":{"name":"level-up","url":""}},
        {"level_learned_at":4,"move_learn_method":{"name":"level-up","url":""}}]},
      {"move":{"name":"solar-beam","url":""},"version_group_details":[
        {"level_learned_at":0,"move_learn_method":{"name":"machine","url":""}}]},
      {"move":{"name":"scratch","url":""},"version_group_details":[
        {"level_learned_at":1,"move_learn_method":{"name":"level-up","url":""}}]}
     ]}
    """
}
