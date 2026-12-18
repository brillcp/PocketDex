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

        let reward = await rewards().award(to: owned, of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)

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

    @Test("Evolution is offered only with a level-up")
    func evolutionOnLevelUp() async {
        let charmander = species(id: 4, name: "charmander")
        let charmeleon = species(id: 5, name: "charmeleon")
        let tiny = species(id: 10, name: "caterpie", baseExperience: 1)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let rewards = rewards(evolution: charmeleon)

        let small = await rewards.award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: tiny, at: 2, paysMoney: true)
        let big = await rewards.award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)

        #expect(!small.levelledUp)
        #expect(small.evolution == nil)
        #expect(big.evolution?.id == 5)
    }

    // MARK: - Prize money

    @Test("A win pays the prize money for the opponent's level into the wallet")
    func winPays() async {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)

        let reward = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 7, paysMoney: true)

        #expect(reward.money == PrizeMoney.forWin(over: 7))
        #expect(wallet.money == PrizeMoney.forWin(over: 7))
    }

    @Test("A catch or a draw gives experience but no money")
    func noMoney() async {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)

        let reward = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 7, paysMoney: false)

        #expect(reward.experience > 0)
        #expect(reward.money == 0)
        #expect(wallet.money == 0)
    }

    // MARK: - Conclusion

    @Test("A battle's outcome comes from its winner and whether it was a catch")
    func outcomes() {
        #expect(BattleConclusion.outcome(winner: .player, caught: false) == .won)
        #expect(BattleConclusion.outcome(winner: .player, caught: true) == .caught)
        #expect(BattleConclusion.outcome(winner: .opponent, caught: false) == .lost)
        #expect(BattleConclusion.outcome(winner: nil, caught: false) == .draw)
    }

    @Test("A draw gives experience without money, and a loss gives nothing")
    func drawAndLoss() async throws {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards()
        )
        let draw = BattleConclusion(prize: prize, updatesCardLevel: false)
        let loss = BattleConclusion(prize: prize, updatesCardLevel: false)

        await draw.conclude(.draw, on: stage())
        await loss.conclude(.lost, on: stage())

        let reward = try #require(draw.reward)
        #expect(reward.experience > 0)
        #expect(reward.money == 0)
        #expect(draw.isDone)
        #expect(loss.reward == nil)
        #expect(loss.isDone)
        #expect(wallet.money == 0)
    }

    // MARK: - Item drops

    @Test("A wild win drops an item the beaten Pokémon was holding into My bag")
    func wildWinDrops() async throws {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = holding(species(id: 16, name: "pidgey", baseExperience: 50), [HeldItem(name: "pecha-berry", rarity: 30)])
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name }), dropsItems: true
        )

        let reward = await prize.award(paysMoney: true)

        #expect(reward.drop == "pecha-berry")
        #expect(wallet.count(of: "pecha-berry") == 1)
    }

    @Test("A catch or a draw drops nothing, nor does a win between two devices")
    func noDropWithoutWildWin() async throws {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = holding(species(id: 16, name: "pidgey", baseExperience: 50), [HeldItem(name: "pecha-berry", rarity: 100)])
        let fighter = store.addPokemon(charmander, level: 5)
        let wild = BattlePrize(
            fighter: fighter, fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name }), dropsItems: true
        )
        let versus = BattlePrize(
            fighter: fighter, fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name })
        )

        #expect(await wild.award(paysMoney: false).drop == nil, "A catch or a draw")
        #expect(await versus.award(paysMoney: true).drop == nil, "A win between two devices")
        #expect(wallet.count(of: "pecha-berry") == 0)
    }

    @Test("The results bring in a dropped item after the money")
    func resultsShowDrop() async {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = holding(species(id: 16, name: "pidgey", baseExperience: 50), [HeldItem(name: "pecha-berry", rarity: 30)])
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name }), dropsItems: true
        )
        let sequence = BattleResultsSequence(reward: await prize.award(paysMoney: true), pace: 0)
        #expect(!sequence.hasReached(.drop))

        await sequence.play(moveCount: 0)

        #expect(sequence.hasReached(.drop))
    }

    @Test("A dropped item flies over to the player's Pokémon, which flashes as it lands")
    func dropFliesOver() async throws {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = holding(species(id: 16, name: "pidgey", baseExperience: 50), [HeldItem(name: "pecha-berry", rarity: 30)])
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: pidgey, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name }), dropsItems: true
        )
        let stage = stage()
        let conclusion = BattleConclusion(prize: prize, updatesCardLevel: true)

        await conclusion.conclude(.won, on: stage)

        #expect(stage.animator.cues(for: .player).itemTick == 1)
        #expect(stage.animator.thrownItem == nil, "Gone once it has landed")
    }

    @Test("A treasure can drop, to sell in the Market")
    func treasureDrops() async throws {
        let charmander = species(id: 4, name: "charmander")
        let shellder = holding(species(id: 90, name: "shellder"), [HeldItem(name: "pearl", rarity: 5)])
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: shellder, opponentLevel: 5, rewards: rewards(drop: { species, _ in species.heldItems.first?.name }), dropsItems: true
        )

        #expect(await prize.award(paysMoney: true).drop == "pearl")
        #expect(wallet.count(of: "pearl") == 1)
    }

    @Test("The drop is rolled for the beaten species at the level it was met")
    func dropRolledForOpponent() async throws {
        let charmander = species(id: 4, name: "charmander")
        let pikachu = species(id: 25, name: "pikachu")
        let prize = BattlePrize(
            fighter: store.addPokemon(charmander, level: 5), fighterSpecies: charmander,
            opponentSpecies: pikachu, opponentLevel: 7,
            rewards: rewards(drop: { species, level in
                species.id == 25 && level == 7 ? "oran-berry" : nil
            }),
            dropsItems: true
        )

        #expect(await prize.award(paysMoney: true).drop == "oran-berry")
    }

    // MARK: - Results animations

    @Test("The results play the level-ups one by one, then the money, then the moves, then the buttons")
    func resultsSequence() async {
        let charmander = species(id: 4, name: "charmander")
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let reward = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)
        let sequence = BattleResultsSequence(reward: reward, pace: 0)
        #expect(sequence.shownLevel == reward.before.level)
        #expect(sequence.shownGained == BattleResultsSequence.gained(in: reward.before))
        #expect(sequence.balance(from: wallet.money) == wallet.money - reward.money, "Before the prize floats up")

        await sequence.play(moveCount: reward.newMoves.count)

        #expect(sequence.shownLevel == reward.after.level)
        #expect(sequence.shownGained == BattleResultsSequence.gained(in: reward.after))
        #expect(sequence.shownNeeded == reward.after.experienceToNextLevel + sequence.shownGained, "This level's span, as the bar")
        #expect(sequence.experiencePopups.shownCount == 1)
        #expect(sequence.barFraction == reward.after.progressToNextLevel)
        #expect(sequence.levelPopups.shownCount == reward.after.level - reward.before.level, "A \"+1\" per level")
        #expect(sequence.moneyPopups.shownCount == 1)
        #expect(sequence.balance(from: wallet.money) == wallet.money)
        #expect(sequence.shownMoveCount == reward.newMoves.count)
        #expect(sequence.hasReached(.done))
    }

    @Test("Without a level-up or prize, the bar just fills and no money floats up")
    func resultsWithoutLevelUp() async {
        let charmander = species(id: 4, name: "charmander")
        let caterpie = species(id: 10, name: "caterpie", baseExperience: 1)
        let reward = await rewards().award(to: store.addPokemon(charmander, level: 5), of: charmander, forDefeating: caterpie, at: 2, paysMoney: false)
        let sequence = BattleResultsSequence(reward: reward, pace: 0)

        await sequence.play(moveCount: 0)

        #expect(!reward.levelledUp)
        #expect(sequence.levelPopups.shownCount == 0)
        #expect(sequence.moneyPopups.shownCount == 0)
        #expect(sequence.barFraction == reward.after.progressToNextLevel)
        #expect(sequence.hasReached(.done))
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
        charmander.evolutionChainId = "1"
        _ = species(id: 5, name: "charmeleon")
        let checker = LevelEvolutions(evolutionService: StubEvolutions(chain: chain), species: SpeciesStore(modelContext: container.mainContext))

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
        let reward = await rewards(evolution: charmeleon).award(to: owned, of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)
        let catalog = StubCatalog(allMoves: [Fixtures.move("smokescreen"), Fixtures.move("fire-fang", type: "fire")])
        let viewModel = BattleResultsViewModel(reward: reward, store: store, catalog: catalog, audioPlayer: SilentAudio(), evolutionDuration: .zero, pace: 0)
        await viewModel.playResults()
        #expect(viewModel.evolutionOffer?.id == 5)

        await viewModel.evolve()

        #expect(viewModel.phase == .evolved)
        #expect(viewModel.sequence.shownMoveCount == 2, "The evolution's moves come in too")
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
        let reward = await rewards(evolution: charmeleon).award(to: owned, of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)
        let viewModel = BattleResultsViewModel(reward: reward, store: store, catalog: StubCatalog(), audioPlayer: SilentAudio(), evolutionDuration: .zero, pace: 0)
        await viewModel.playResults()

        viewModel.declineEvolution()
        await viewModel.evolve()

        #expect(viewModel.evolutionOffer == nil)
        #expect(viewModel.phase == .summary)
        #expect(owned.speciesID == 4)
    }

    @Test("Evolving is offered only once the rewards have played")
    func offerAfterRewards() async {
        let charmander = species(id: 4, name: "charmander")
        let charmeleon = species(id: 5, name: "charmeleon")
        let owned = store.addPokemon(charmander, level: 5)
        let pidgey = species(id: 16, name: "pidgey", baseExperience: 50)
        let reward = await rewards(evolution: charmeleon).award(to: owned, of: charmander, forDefeating: pidgey, at: 5, paysMoney: true)
        let viewModel = BattleResultsViewModel(reward: reward, store: store, catalog: StubCatalog(), audioPlayer: SilentAudio(), evolutionDuration: .zero, pace: 0)

        #expect(viewModel.evolutionOffer == nil)
        await viewModel.evolve()
        #expect(owned.speciesID == 4, "No evolving before the rewards have played")

        await viewModel.playResults()
        #expect(viewModel.evolutionOffer?.id == 5)
    }
}

// MARK: - Private functions

private extension AfterBattleTests {
    var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }
    var wallet: BagStore { BagStore(modelContext: container.mainContext) }

    /// `drop` picks the dropped item from what's held; by default
    /// PokeBattleKit's roll.
    func rewards(evolution: Pokemon? = nil, drop: (@MainActor (Pokemon, Int) -> String?)? = nil) -> BattleRewards {
        var rewards = BattleRewards(store: store, wallet: wallet, bag: wallet, evolutions: FixedEvolution(species: evolution))
        if let drop { rewards.rollDrop = drop }
        return rewards
    }

    /// `pokemon`, holding `items` when met in the wild.
    func holding(_ pokemon: Pokemon, _ items: [HeldItem]) -> Pokemon {
        pokemon.heldItemNames = items.map(\.name)
        pokemon.heldItemRarities = items.map(\.rarity)
        return pokemon
    }

    func stage() -> BattleStage {
        BattleStage(
            player: .init(id: 4, name: "Charmander", frontSprite: "", cry: nil),
            opponent: .init(id: 16, name: "Pidgey", frontSprite: "", cry: nil),
            moves: [],
            state: Fixtures.state(),
            entrance: .wild,
            services: .test()
        )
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
