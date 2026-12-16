import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Owned Pokémon")
struct OwnedPokemonTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let charmanderMoves = Learnset([
        .init(move: "scratch", level: 1), .init(move: "growl", level: 1), .init(move: "ember", level: 4),
        .init(move: "smokescreen", level: 8), .init(move: "dragon-breath", level: 12), .init(move: "slash", level: 20),
    ])

    @Test("A new Pokémon knows its species' moves up to its level and carries them")
    func newPokemon() {
        let owned = OwnedPokemon(species: charmander(), level: 5)

        #expect(owned.level == 5)
        #expect(owned.experience == 135)
        #expect(owned.learnedMoves == ["growl", "scratch", "ember"])
        #expect(owned.carriedMoves == ["growl", "scratch", "ember"])
    }

    @Test("Caught past four moves, it carries the last four learned")
    func lastFour() {
        let owned = OwnedPokemon(species: charmander(), level: 15)

        #expect(owned.learnedMoves.count == 5)
        #expect(owned.carriedMoves == ["scratch", "ember", "smokescreen", "dragon-breath"])
    }

    @Test("Experience levels it up and teaches new moves, which pile up")
    func levelUp() throws {
        let owned = OwnedPokemon(species: charmander(), level: 5)
        let small = owned.gain(10, learnset: charmanderMoves)
        #expect(small == nil)

        let growth = try #require(owned.gain(2400, learnset: charmanderMoves))
        #expect(growth.levelUp.from == 5)
        #expect(growth.levelUp.to == 16)
        #expect(growth.newMoves == ["smokescreen", "dragon-breath"])
        #expect(owned.level == 16)
        #expect(owned.experience == 2545)
        #expect(owned.learnedMoves == ["growl", "scratch", "ember", "smokescreen", "dragon-breath"])
        #expect(owned.carriedMoves == ["growl", "scratch", "ember", "smokescreen"], "Only while fewer than four")
    }

    @Test("Evolving changes the species, keeps the level and learns the new species' moves")
    func evolve() {
        let owned = OwnedPokemon(species: charmander(), level: 16)
        let charmeleon = Fixtures.pokemon(
            id: 5, name: "Charmeleon", growthRateName: "medium-slow",
            learnset: Learnset([.init(move: "scratch", level: 1), .init(move: "fire-fang", level: 0)]),
            in: container.mainContext
        )
        let learned = owned.evolve(into: charmeleon)

        #expect(owned.speciesID == 5)
        #expect(owned.level == 16)
        #expect(learned == ["fire-fang"])
    }

    @Test("Carries up to four learned moves, in order, without repeats")
    func carry() {
        let owned = OwnedPokemon(species: charmander(), level: 15)
        owned.carry(["slash", "ember", "ember", "growl", "scratch", "smokescreen"])
        #expect(owned.carriedMoves == ["ember", "growl", "scratch", "smokescreen"], "Slash isn't learned yet")

        owned.carry(["slash"])
        #expect(owned.carriedMoves == ["ember", "growl", "scratch", "smokescreen"], "Nothing learned: unchanged")
    }

    @Test("The store adds Pokémon and marks their species caught")
    func store() {
        let store = OwnedPokemonStore(modelContext: container.mainContext)
        let species = charmander()
        let first = store.addPokemon(species, level: 5)
        let second = store.addPokemon(species, level: 9)

        #expect(species.isCaught)
        #expect(Set(store.ownedPokemon().map(\.id)) == [first.id, second.id])
    }

    @Test("The store awards experience with the species' own moves")
    func storeAwards() throws {
        let store = OwnedPokemonStore(modelContext: container.mainContext)
        let owned = store.addPokemon(charmander(), level: 5)
        let growth = try #require(store.awardExperience(2400, to: owned))

        #expect(growth.newMoves == ["smokescreen", "dragon-breath"])
        #expect(store.ownedPokemon().first?.level == 16)
    }

    @Test("Its snapshot changes with anything it stores, HP and status included")
    func snapshot() {
        let pokemon = OwnedPokemon(species: charmander(), level: 5)
        let before = pokemon.snapshot

        pokemon.condition = PokemonCondition(hpLost: 3, status: .burn)
        #expect(pokemon.snapshot != before)

        let hurt = pokemon.snapshot
        pokemon.gain(1, learnset: Learnset([]))
        #expect(pokemon.snapshot != hurt)
    }

    @Test("It keeps a combatant's condition, sleep turns included, and the Healing Center clears it")
    func condition() {
        let pokemon = OwnedPokemon(species: charmander(), level: 5)
        pokemon.condition = PokemonCondition(hpLost: 4, status: .sleep, sleepTurns: 2)

        #expect(pokemon.status == .sleep)
        #expect(pokemon.sleepTurns == 2)
        #expect(pokemon.needsHealing)

        pokemon.heal()
        #expect(pokemon.condition == .healthy)
    }

    @Test("It keeps the PP its moves used, also for a move it stops carrying, until healed")
    func pp() {
        let pokemon = OwnedPokemon(species: charmander(), level: 5)
        pokemon.condition = PokemonCondition(ppUsed: ["scratch": 5, "growl": 2])
        #expect(pokemon.condition.ppUsed == ["scratch": 5, "growl": 2])
        #expect(pokemon.needsHealing)

        // A battle with only Scratch: Growl's used PP stays.
        let scratch = MoveSnapshot(
            name: "scratch", displayName: "Scratch", power: 40, accuracy: 100, priority: 0, damageClass: "physical",
            typeName: "normal", ailment: "none", ailmentChance: 0, drain: 0, healing: 0, effectChance: nil,
            statChangeNames: [], statChangeDeltas: [], isRechargeMove: false, hasSelfDebuff: false, pp: 35
        )
        var combatant = pokemon.withCondition(Combatant(pokemon: PokemonViewModel(pokemon: charmander()), moves: [scratch]))
        #expect(combatant.ppLeft["scratch"] == 30)
        combatant.ppLeft["scratch"] = 28
        pokemon.keepCondition(of: combatant)
        #expect(pokemon.condition.ppUsed == ["scratch": 7, "growl": 2])

        pokemon.heal()
        #expect(pokemon.condition.ppUsed.isEmpty)
    }
}

// MARK: - Private functions

private extension OwnedPokemonTests {
    func charmander() -> Pokemon {
        Fixtures.pokemon(
            id: 4, name: "Charmander", types: ["fire"], growthRateName: "medium-slow",
            learnset: charmanderMoves, in: container.mainContext
        )
    }
}
