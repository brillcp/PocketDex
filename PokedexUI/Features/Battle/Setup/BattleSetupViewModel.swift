import Foundation
import SwiftData
import SwiftUI
import PokeBattleKit

/// Discrete states the setup screen moves through.
///
/// Derived from the view model's inputs rather than stored, so it can never
/// disagree with them.
enum BattleSetupPhase: Equatable {
    /// Rolling the wild level and building the move pools.
    case loading
    /// Player is choosing; fewer than four moves selected.
    case picking
    /// The player's moves are in; "Start" launches the battle.
    case ready
}

/// Drives the move screen before a wild battle: one of the player's
/// Pokémon against a wild one.
///
/// The player picks from the moves their Pokémon has learned, starting
/// from the ones it carries. The wild Pokémon is met at a level rolled from
/// its species and knows the last four moves its species learns by then,
/// as in the games: the same four it carries if it's caught.
@MainActor
@Observable
final class BattleSetupViewModel {
    private let store:      any OwnedPokemonStoring
    private let wildLevels: any WildLevelRolling
    private let catalog:    BattleCatalog
    private let movePools:  MovePoolBuilder
    private let rules:      BattleRules

    /// The player's Pokémon.
    let fighter:         OwnedPokemon
    let playerSummary:   Pokemon
    let opponentSummary: Pokemon
    let selection = MoveSelection(loadoutSize: OwnedPokemon.maxCarriedMoves)

    var playerPokemon:   PokemonViewModel?
    var opponentPokemon: PokemonViewModel?
    /// The wild Pokémon's level; `nil` until `prepare()` has rolled it.
    var opponentLevel:   Int?
    /// The moves the wild Pokémon knows; `nil` until `prepare()`.
    var opponentLoadout: [Move]?
    var errorMessage:    String?

    /// `fighter` is the player's Pokémon, of species `fighterSpecies`.
    init(
        fighter: OwnedPokemon,
        fighterSpecies: Pokemon,
        opponent: Pokemon,
        store: any OwnedPokemonStoring,
        wildLevels: any WildLevelRolling,
        catalog: BattleCatalog,
        movePools: MovePoolBuilder,
        rules: BattleRules
    ) {
        self.fighter         = fighter
        self.playerSummary   = fighterSpecies
        self.opponentSummary = opponent
        self.store           = store
        self.wildLevels      = wildLevels
        self.catalog         = catalog
        self.movePools       = movePools
        self.rules           = rules
    }
}

// MARK: - Public functions
extension BattleSetupViewModel {
    /// For move effectiveness labels; `nil` while the catalogue loads.
    var typeChart: TypeChart? { catalog.typeChart }
    /// The player's Pokémon's level.
    var playerLevel: Int { fighter.level }

    var phase: BattleSetupPhase {
        guard playerPokemon != nil,
              opponentPokemon != nil,
              opponentLoadout != nil,
              !selection.pool.isEmpty
        else { return .loading }
        return selection.isFull ? .ready : .picking
    }

    func prepare() async {
        let player   = PokemonViewModel(pokemon: playerSummary)
        let opponent = PokemonViewModel(pokemon: opponentSummary)
        self.playerPokemon   = player
        self.opponentPokemon = opponent

        // The move catalogue loads at launch; wait for it (or retry it, if
        // that load failed) before building movepools from it.
        do {
            try await catalog.load()
        } catch {
            errorMessage = Localized("battleSetup.error.catalogue")
            return
        }
        guard let chart = catalog.typeChart else {
            errorMessage = Localized("battleSetup.error.catalogue")
            return
        }

        let level = await wildLevels.level(for: opponentSummary)
        let fighterCombatant = Combatant(pokemon: player, moves: [], rules: rules, level: playerLevel)
        let wildCombatant = Combatant(pokemon: opponent, moves: [], rules: rules, level: level)

        let playerMoves = movePools.moves(named: fighter.learnedMoves)
        let wildMoves = wildLoadout(level: level, wild: wildCombatant, against: fighterCombatant, typeChart: chart)
        guard !playerMoves.isEmpty else {
            errorMessage = Localized("battleSetup.error.movepool", playerSummary.name)
            return
        }
        guard !wildMoves.isEmpty else {
            errorMessage = Localized("battleSetup.error.movepool", opponentSummary.name)
            return
        }

        // Best moves for this matchup first, then the carried ones selected
        // and moved to the top, so the strongest swaps sit right below them.
        selection.load(ranked: LoadoutStrategy.shortlist(
            fighter: fighterCombatant, opponent: wildCombatant, moves: playerMoves, typeChart: chart, limit: playerMoves.count
        ))
        selection.recommend(fighter.carriedMoves.compactMap { name in playerMoves.first { $0.name == name } })
        opponentLevel = level
        opponentLoadout = wildMoves
    }

    /// Saves the picked moves as the ones the player's Pokémon carries.
    func carrySelection() {
        store.setCarriedMoves(selection.selectedMoves.map(\.name), for: fighter)
    }
}

// MARK: - Private functions
private extension BattleSetupViewModel {
    /// The last four moves the wild Pokémon's species learns by `level`. A
    /// species PokeAPI lists no level-up moves for (some forms) takes the
    /// best four it can learn at all instead.
    func wildLoadout(level: Int, wild: Combatant, against fighter: Combatant, typeChart: TypeChart) -> [Move] {
        let known = opponentSummary.learnset.moves(upTo: level).suffix(OwnedPokemon.maxCarriedMoves)
        if !known.isEmpty {
            return movePools.moves(named: Array(known))
        }
        return LoadoutStrategy.heuristicPick(
            fighter: wild, opponent: fighter, moves: movePools.moves(for: opponentSummary), typeChart: typeChart
        )
    }
}
