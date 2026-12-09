import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("After a battle")
struct AfterBattleTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let learnset = Learnset([
        .init(move: "scratch", level: 1), .init(move: "growl", level: 1),
        .init(move: "ember", level: 4), .init(move: "smokescreen", level: 7),
    ])

    // MARK: - Experience

    @Test("A win gives the Gen V experience times the multiplier, and its level-ups and moves")
    func experience() async throws {
        let charmander = species(id: 4, name: "charmander")
        let owned = store.addPokemon(charmander, level: 5)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)

        let reward = await rewards().award(to: owned, of: charmander, forDefeating: pidgey, at: 5)

        let points = Experience.gained(
            baseExperience: 50, level: 5, winnerLevel: 5, multiplier: BattleRewards.experienceMultiplier
        )
        var expected = LevelProgress(level: 5, rate: .mediumSlow)
        expected.gain(points)
        #expect(reward.experience == points)
        #expect(reward.before == LevelProgress(level: 5, rate: .mediumSlow))
        #expect(reward.after == expected)
        #expect(owned.level == expected.level, "Saved on the Pokémon")
        #expect(reward.levelledUp)
        #expect(reward.newMoves == ["smokescreen"])
        #expect(owned.carriedMoves.contains("smokescreen"), "Fewer than four carried, so it's carried too")
    }

    @Test("The bar fills to full at each level gained, then on to where it is now")
    func barFills() async {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let tiny = species(id: 10, name: "caterpie", baseExperience: 1)

        let big = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 5)
        let small = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: tiny, at: 2)

        let fills = big.barFills
        #expect(fills.first == .init(level: 5, start: 0, end: 1))
        #expect(fills.map(\.level) == Array(5...big.after.level))
        #expect(fills.dropFirst().allSatisfy { $0.start == 0 })
        #expect(fills.last?.end == big.after.progressToNextLevel)
        #expect(small.barFills == [.init(level: 5, start: 0, end: small.after.progressToNextLevel)])
    }

    @Test("Evolution is offered only with a level-up")
    func evolutionOnLevelUp() async {
        let charmander = species(id: 4, name: "charmander")
        let charmeleon = species(id: 5, name: "charmeleon")
        let tiny = species(id: 10, name: "caterpie", baseExperience: 1)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let rewards = rewards(evolution: charmeleon)

        let small = await rewards.award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: tiny, at: 2)
        let big = await rewards.award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 5)

        #expect(!small.levelledUp)
        #expect(small.evolution == nil)
        #expect(big.evolution?.id == 5)
    }

    // MARK: - Evolution chains

    @Test("A chain lists a species' evolutions by level, with their ids")
    func levelEvolutions() {
        let chain = EvolutionChain(chain: link("charmander", id: 4, [
            link("charmeleon", id: 5, level: 16, [link("charizard", id: 6, level: 36)]),
        ]))
        #expect(chain.levelEvolutions(of: "charmander") == [LevelEvolution(species: "charmeleon", minLevel: 16)])
        #expect(chain.levelEvolutions(of: "charizard").isEmpty)
        #expect(chain.speciesID(named: "charizard") == 6)
    }

    @Test("A Pokémon can evolve once it reaches the level")
    func canEvolve() async {
        let chain = EvolutionChain(chain: link("charmander", id: 4, [link("charmeleon", id: 5, level: 16)]))
        let charmander = species(id: 4, name: "charmander")
        _ = species(id: 5, name: "charmeleon")
        let checker = LevelEvolutions(evolutionService: StubEvolutions(chain: chain), store: store)

        let young = await checker.evolution(for: store.addPokemon(charmander, level: 15))
        let ready = await checker.evolution(for: store.addPokemon(charmander, level: 16))

        #expect(young == nil)
        #expect(ready?.id == 5)
    }

    // MARK: - Results

    @Test("Evolving turns the Pokémon into the new species and teaches its moves")
    func evolve() async throws {
        let charmander = species(id: 4, name: "charmander")
        let charmeleon = species(id: 5, name: "charmeleon")
        charmeleon.levelUpMoveNames = ["fire-fang"]
        charmeleon.levelUpMoveLevels = [1]
        let owned = store.addPokemon(charmander, level: 5)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let reward = await rewards(evolution: charmeleon).award(to: owned, of: charmander, forDefeating: pidgey, at: 5)
        let catalog = StubCatalog(allMoves: [Fixtures.move("smokescreen"), Fixtures.move("fire-fang", type: "fire")])
        let viewModel = BattleResultsViewModel(reward: reward, store: store, catalog: catalog, evolutionDuration: .zero)
        #expect(viewModel.evolutionOffer?.id == 5)

        await viewModel.evolve()

        #expect(viewModel.phase == .evolved)
        #expect(viewModel.species.id == 5)
        #expect(owned.speciesID == 5)
        #expect(viewModel.evolutionMoves == ["fire-fang"])
        #expect(viewModel.newMoves.map(\.name) == ["smokescreen", "fire-fang"], "Battle moves first, then evolution's")
        #expect(viewModel.evolutionOffer == nil)
    }

    @Test("Not now keeps the Pokémon as it is")
    func decline() async {
        let charmander = species(id: 4, name: "charmander")
        let charmeleon = species(id: 5, name: "charmeleon")
        let owned = store.addPokemon(charmander, level: 5)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let reward = await rewards(evolution: charmeleon).award(to: owned, of: charmander, forDefeating: pidgey, at: 5)
        let viewModel = BattleResultsViewModel(reward: reward, store: store, catalog: StubCatalog(), evolutionDuration: .zero)

        viewModel.declineEvolution()
        await viewModel.evolve()

        #expect(viewModel.evolutionOffer == nil)
        #expect(viewModel.phase == .summary)
        #expect(owned.speciesID == 4)
    }
}

// MARK: - Private functions

private extension AfterBattleTests {
    var store: TrainerStore { TrainerStore(modelContext: container.mainContext) }

    func rewards(evolution: Pokemon? = nil) -> BattleRewards {
        BattleRewards(store: store, evolutions: FixedEvolution(species: evolution))
    }

    func species(id: Int, name: String, baseExperience: Int = 60) -> Pokemon {
        let pokemon = Fixtures.pokemon(
            id: id, name: name, growthRateName: "medium-slow", learnset: learnset, in: container.mainContext
        )
        pokemon.baseExperience = baseExperience
        return pokemon
    }

    /// A chain link for the species with `id`, evolving by level-up at
    /// `level` when given.
    func link(_ name: String, id: Int, level: Int? = nil, _ next: [EvolutionLink] = []) -> EvolutionLink {
        let details = level.map {
            [EvolutionDetail(
                minLevel: $0, trigger: SpeciesRef(name: "level-up", url: nil),
                item: nil, heldItem: nil, timeOfDay: nil, minHappiness: nil
            )]
        } ?? []
        return EvolutionLink(
            species: SpeciesRef(name: name, url: "https://pokeapi.co/api/v2/pokemon-species/\(id)/"),
            evolvesTo: next,
            evolutionDetails: details
        )
    }
}
