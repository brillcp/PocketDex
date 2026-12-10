import Foundation
import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Wild battles")
struct WildBattleTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    // MARK: - Evolution stage

    @Test("Each stage of a levelling line is placed by its evolution level")
    func levellingLine() {
        let chain = EvolutionChain(chain: link("bulbasaur", [
            link("ivysaur", level: 16, [link("venusaur", level: 32)]),
        ]))
        #expect(chain.wildStage(of: "bulbasaur") == .firstOfLine)
        #expect(chain.wildStage(of: "ivysaur") == .evolvesAt(level: 16))
        #expect(chain.wildStage(of: "venusaur") == .evolvesAt(level: 32))
    }

    @Test("A stage reached another way keeps the level of the one before")
    func otherWay() {
        let chain = EvolutionChain(chain: link("gastly", [
            link("haunter", level: 25, [link("gengar", trigger: "trade")]),
        ]))
        #expect(chain.wildStage(of: "gengar") == .evolvesOtherwise(previousLevel: 25))
    }

    @Test("Every branch is searched")
    func branches() {
        let chain = EvolutionChain(chain: link("eevee", [
            link("vaporeon", trigger: "use-item"),
            link("jolteon", trigger: "use-item"),
        ]))
        #expect(chain.wildStage(of: "jolteon") == .evolvesOtherwise(previousLevel: nil))
    }

    @Test("A species alone in its chain has no line, and one not in it isn't placed")
    func alone() {
        let chain = EvolutionChain(chain: link("snorlax"))
        #expect(chain.wildStage(of: "snorlax") == .noLine)
        #expect(chain.wildStage(of: "pikachu") == nil)
    }

    // MARK: - Wild levels

    @Test("A wild Pokémon's levels come from its place in the chain")
    func rangeFromChain() async {
        let ivysaur = species(id: 2, name: "ivysaur")
        let range = await wildLevels(bulbasaurLine).range(for: ivysaur)
        #expect(range == 16...(16 + WildLevel.evolvedSpread))
    }

    @Test("A form is placed by its base species")
    func form() async {
        let mega = species(id: 10033, name: "venusaur-mega")
        let range = await wildLevels(bulbasaurLine).range(for: mega)
        #expect(range == 32...(32 + WildLevel.evolvedSpread))
    }

    @Test("Legendary and mythical Pokémon are met late, whatever their chain")
    func legendary() async {
        let mewtwo = species(id: 150, name: "mewtwo")
        mewtwo.isLegendary = true
        let mew = species(id: 151, name: "mew")
        mew.isMythical = true
        let mewtwoRange = await wildLevels(nil).range(for: mewtwo)
        let mewRange = await wildLevels(nil).range(for: mew)
        #expect(mewtwoRange == WildLevel.legendaryRange)
        #expect(mewRange == WildLevel.legendaryRange)
    }

    @Test("Without a chain, base stats place it")
    func noChain() async {
        let pokemon = species(id: 143, name: "snorlax")
        let total = Fixtures.statLookup.values.reduce(0, +)
        let expected = WildLevel.range(stage: .noLine, baseStatTotal: total, isLegendary: false)
        let range = await wildLevels(nil).range(for: pokemon)
        #expect(range == expected)
    }

    @Test("The rolled level is in range")
    func roll() async {
        let ivysaur = species(id: 2, name: "ivysaur")
        let levels = wildLevels(bulbasaurLine)
        let range = await levels.range(for: ivysaur)
        for _ in 0..<20 {
            let level = await levels.level(for: ivysaur)
            #expect(range.contains(level))
        }
    }

    // MARK: - Fighter picker

    @Test("The picker lists your Pokémon with their species, skipping any the Pokédex lacks")
    func fighters() {
        let context = container.mainContext
        let store = OwnedPokemonStore(modelContext: context)
        let charmander = Fixtures.pokemon(id: 4, name: "charmander", in: context)
        let owned = store.addPokemon(charmander, level: 5)
        let stray = OwnedPokemon(speciesID: 9999, level: 3, growthRate: .medium, learnedMoves: [])
        context.insert(stray)

        let viewModel = FighterPickerViewModel(
            opponent: charmander,
            members: TeamMembers(species: SpeciesStore(modelContext: container.mainContext), catalog: StubCatalog(), rules: .standard)
        ) { _ in
            fatalError("Not opened in this test")
        }
        viewModel.update(owned: [owned, stray])

        #expect(viewModel.fighters.map(\.owned.id) == [owned.id])
        #expect(viewModel.fighters.first?.species.id == 4)
    }
}

// MARK: - Private functions

private extension WildBattleTests {
    var bulbasaurLine: EvolutionChain {
        EvolutionChain(chain: link("bulbasaur", [
            link("ivysaur", level: 16, [link("venusaur", level: 32)]),
        ]))
    }

    func species(id: Int, name: String) -> Pokemon {
        let pokemon = Fixtures.pokemon(id: id, name: name, in: container.mainContext)
        pokemon.evolutionChainId = "1"
        return pokemon
    }

    func wildLevels(_ chain: EvolutionChain?) -> WildLevels {
        WildLevels(evolutionService: StubEvolutions(chain: chain))
    }

    /// A chain link. The first stage has no trigger; a later one evolves by
    /// `trigger`, at `level` when given.
    func link(_ name: String, level: Int? = nil, trigger: String? = nil, _ next: [EvolutionLink] = []) -> EvolutionLink {
        let triggerName = trigger ?? (level == nil ? nil : "level-up")
        let details = triggerName.map {
            [EvolutionDetail(
                minLevel: level, trigger: SpeciesRef(name: $0, url: nil),
                item: nil, heldItem: nil, timeOfDay: nil, minHappiness: nil
            )]
        } ?? []
        return EvolutionLink(species: SpeciesRef(name: name, url: nil), evolvesTo: next, evolutionDetails: details)
    }
}
