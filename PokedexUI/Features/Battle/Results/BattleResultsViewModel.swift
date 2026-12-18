import Foundation
import Observation
import PokeBattleKit

/// Drives `BattleResultsView`: what the player's Pokémon gained in a wild
/// battle, played step by step (`sequence`), and its evolution when a
/// level-up reached one.
///
/// Evolving is offered once the rewards have played, not forced: "Not now"
/// keeps the Pokémon as it is, and the offer comes again after its next
/// level-up.
@MainActor
@Observable
final class BattleResultsViewModel: Identifiable {
    enum Phase: Equatable {
        /// The experience, level and new moves; evolution is offered here.
        case summary
        /// The evolution plays.
        case evolving
        /// It has evolved.
        case evolved
    }

    private let store: any OwnedPokemonStoring
    /// For the new moves' details.
    private let catalog: any BattleCatalogReading
    private let audioPlayer: AudioPlaying
    /// How long the evolution plays before the new species shows.
    private let evolutionDuration: Duration

    let reward: BattleReward
    /// The reward animations, step by step.
    let sequence: BattleResultsSequence
    private(set) var phase: Phase = .summary
    /// The species shown: the one it fought as, then the one it evolved into.
    private(set) var species: Pokemon
    /// "Not now" was chosen.
    private(set) var declinedEvolution = false
    /// Moves learned by evolving.
    private(set) var evolutionMoves: [String] = []

    init(
        reward: BattleReward,
        store: any OwnedPokemonStoring,
        catalog: any BattleCatalogReading,
        audioPlayer: AudioPlaying,
        evolutionDuration: Duration = .seconds(2),
        pace: Double = 1
    ) {
        self.reward = reward
        self.sequence = BattleResultsSequence(reward: reward, pace: pace)
        self.store = store
        self.catalog = catalog
        self.audioPlayer = audioPlayer
        self.evolutionDuration = evolutionDuration
        self.species = reward.species
    }
}

// MARK: - Public functions
extension BattleResultsViewModel {
    /// Plays the cry, then the rewards: the experience and level-ups, the
    /// prize money, a catch, a dropped item and the new moves.
    func playResults() async {
        await playCry()
        await sequence.play(moveCount: newMoves.count)
    }

    /// Moves learned in the battle, then by evolving, in the order learned.
    /// Any the move catalogue doesn't have are left out.
    var newMoves: [Move] {
        (reward.newMoves + evolutionMoves).compactMap { catalog.move(named: $0) }
    }

    /// The species it can evolve into, while the offer stands: once the
    /// rewards have played.
    var evolutionOffer: Pokemon? {
        guard sequence.hasReached(.done), phase == .summary, !declinedEvolution else { return nil }
        return reward.evolution
    }

    /// Plays the evolution, turns the Pokémon into the new species with its
    /// cry, then brings in the moves it learned by evolving.
    func evolve() async {
        guard let target = evolutionOffer else { return }
        phase = .evolving
        try? await Task.sleep(for: evolutionDuration)
        evolutionMoves = store.evolve(reward.pokemon, into: target)
        species = target
        phase = .evolved
        await playCry()
        await sequence.revealMoves(upTo: newMoves.count)
    }

    func declineEvolution() {
        declinedEvolution = true
    }
}

// MARK: - Private functions
private extension BattleResultsViewModel {
    /// Plays the cry of the species shown.
    func playCry() async {
        guard let cry = species.cries.latest else { return }
        await audioPlayer.play(from: cry)
    }
}

/// Identity only, for pushing the results with `navigationDestination(item:)`.
extension BattleResultsViewModel: Hashable {
    nonisolated static func == (lhs: BattleResultsViewModel, rhs: BattleResultsViewModel) -> Bool {
        lhs === rhs
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}
