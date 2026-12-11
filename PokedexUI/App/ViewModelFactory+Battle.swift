import Foundation
import PokeBattleKit

// MARK: - Screens
extension ViewModelFactory {
    /// The fighter picker for challenging a wild `opponent` with one of the
    /// player's Pokémon, and the loadout screen it pushes for the chosen
    /// fighter.
    @MainActor
    func fighterPicker(against opponent: Pokemon) -> FighterPickerViewModel {
        FighterPickerViewModel(
            opponent: opponent,
            members: teamMembers,
            makeSetup: { fighter in battleSetup(fighter: fighter, opponent: opponent) }
        )
    }

    @MainActor
    func battleSetup(fighter: FighterPickerViewModel.Fighter, opponent: Pokemon) -> BattleSetupViewModel {
        BattleSetupViewModel(
            fighter: fighter.owned,
            fighterSpecies: fighter.species,
            opponent: opponent,
            store: owned,
            wildLevels: WildLevels(evolutionService: container.evolutionService),
            catalog: container.battleCatalog,
            movePools: movePools,
            rules: container.battleRules
        )
    }

    /// A wild battle: the player's `fighter`, shown as `player`, against a
    /// wild `opponent` at `opponentLevel`.
    @MainActor
    func battle(
        fighter: OwnedPokemon,
        player: PokemonViewModel,
        opponent: PokemonViewModel,
        opponentLevel: Int,
        playerMoves: [Move],
        opponentMoves: [Move]
    ) -> BattleViewModel {
        BattleViewModel(
            fighter: fighter,
            player: player,
            opponent: opponent,
            opponentLevel: opponentLevel,
            playerMoves: playerMoves,
            opponentMoves: opponentMoves,
            playerBag: bag.battleBag(),
            wild: wildEncounter(with: opponent),
            difficulty: Self.wildDifficulty,
            aiService: container.battleAI,
            services: container.battleServices,
            store: owned,
            bag: bag,
            rewards: rewards
        )
    }

    /// What the player's Pokémon gained in a wild battle, and its evolution.
    @MainActor
    func battleResults(for reward: BattleReward) -> BattleResultsViewModel {
        BattleResultsViewModel(reward: reward, store: owned, catalog: container.battleCatalog)
    }
}

// MARK: - Private
private extension ViewModelFactory {
    /// How the AI plays a wild Pokémon: well, but not always its best move,
    /// and without a bag.
    static let wildDifficulty: Difficulty = .fair

    /// The wild encounter's conditions for Poké Balls: night is 20:00-06:00
    /// on the device clock (Dusk Ball), and a species caught before helps
    /// the Repeat Ball.
    @MainActor
    func wildEncounter(with opponent: PokemonViewModel) -> WildEncounter {
        let hour = Calendar.current.component(.hour, from: .now)
        return WildEncounter(isNight: hour < 6 || hour >= 20, caughtBefore: species.isCaught(opponent.id))
    }
}
