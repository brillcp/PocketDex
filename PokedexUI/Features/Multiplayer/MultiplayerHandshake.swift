import Foundation
import PokeBattleKit

/// The battle handshake once two devices are connected: this device's
/// fighter (one of the player's own Pokémon, by Normal Rules) and its moves,
/// the challenge exchange, and building the battle once both loadouts are
/// in. The lobby (`MultiplayerSetupViewModel`) owns one and
/// forwards the peer's challenge messages to it.
///
/// Whichever side finishes picking first sends its `ChallengePayload` (host
/// as `.challengeProposed`, guest as `.challengeAccepted`) and waits; when a
/// device holds both its own and the peer's payload it builds a
/// `MultiplayerBattleViewModel` locally. Only a `PokemonSummary` snapshot
/// (with the Pokémon's own level, for experience), move names and the bag
/// ("My bag") cross the wire; each device rebuilds `Move`s from its own
/// catalogue. Both Pokémon battle at level 50.
@MainActor
@Observable
final class MultiplayerHandshake {
    /// What a step of the handshake leads to.
    enum Outcome {
        /// Own loadout sent; the peer's hasn't arrived yet.
        case waiting
        /// Both loadouts are in: push this battle.
        case launch(MultiplayerBattleViewModel)
        /// The peer's moves aren't a valid loadout here.
        case invalidPeerLoadout
    }

    /// Both loadouts, from this device's side: what a battle is built from.
    struct Match {
        let role: PeerBattle.Role
        /// The player's Pokémon, which gains the experience.
        let fighter: OwnedPokemon
        let fighterSpecies: Pokemon
        let selfSummary: PokemonSummary
        let selfMoves: [Move]
        let peerSummary: PokemonSummary
        let peerMoves: [Move]
        let selfBag: BattleBag
        let peerBag: BattleBag
    }

    private let multipeer: any PeerMessaging
    private let catalog: any BattleCatalogReading
    private let movePools: MovePoolBuilder
    /// This device's bag, read when the challenge is sent.
    private let bag: any BagStoring
    /// Where the chosen moves are saved as the fighter's carried ones.
    private let store: any OwnedPokemonStoring
    private let makeBattle: @MainActor (Match) -> MultiplayerBattleViewModel
    private var peerChallenge: ChallengePayload<PokemonSummary>?
    /// The bag sent with this device's challenge.
    private var ownBag: BattleBag = .empty
    private(set) var ownChallengeSent = false

    let selection = MoveSelection()
    private(set) var selectedMember: TeamMember?

    /// The chosen fighter's species.
    var selectedPokemon: Pokemon? { selectedMember?.species }

    /// For move effectiveness labels; `nil` while the catalogue loads.
    var typeChart: TypeChart? { catalog.typeChart }

    /// `makeBattle` builds the battle once both loadouts are in (see
    /// `ViewModelFactory`).
    init(
        multipeer: any PeerMessaging,
        catalog: any BattleCatalogReading,
        movePools: MovePoolBuilder,
        bag: any BagStoring,
        store: any OwnedPokemonStoring,
        makeBattle: @escaping @MainActor (Match) -> MultiplayerBattleViewModel
    ) {
        self.multipeer = multipeer
        self.catalog = catalog
        self.movePools = movePools
        self.bag = bag
        self.store = store
        self.makeBattle = makeBattle
    }

    /// Picks `member` to send out, offering the moves it has learned with
    /// the ones it carries selected.
    func select(_ member: TeamMember) {
        selectedMember = member
        let learned = movePools.moves(named: member.owned.learnedMoves)
        selection.load(ranked: learned)
        selection.recommend(member.owned.carriedMoves.compactMap { name in learned.first { $0.name == name } })
    }

    /// Send the chosen loadout to the peer, and save it as the moves the
    /// fighter carries. `nil` if there's nothing to send yet (no full
    /// loadout, or not connected).
    func submit() -> Outcome? {
        guard let member = selectedMember,
              selection.isFull,
              let role = multipeer.role
        else { return nil }
        ownBag = bag.battleBag()
        store.setCarriedMoves(selection.selectionOrder, for: member.owned)
        let payload = ChallengePayload(
            pokemon: PokemonSummary(pokemon: member.species, level: member.owned.level),
            moveNames: selection.selectionOrder,
            bag: ownBag
        )
        switch role {
        case .host:  multipeer.send(.challengeProposed(payload))
        case .guest: multipeer.send(.challengeAccepted(payload))
        }
        ownChallengeSent = true
        return peerChallenge == nil ? .waiting : tryLaunch()
    }

    /// The peer's loadout arrived. `nil` while ours hasn't been sent.
    func receive(_ payload: ChallengePayload<PokemonSummary>) -> Outcome? {
        peerChallenge = payload
        return ownChallengeSent ? tryLaunch() : nil
    }

    func reset() {
        selectedMember = nil
        selection.load(ranked: [])
        ownChallengeSent = false
        peerChallenge = nil
        ownBag = .empty
    }
}

// MARK: - Private
private extension MultiplayerHandshake {
    func tryLaunch() -> Outcome? {
        guard let peerChallenge,
              let role = multipeer.role,
              let member = selectedMember
        else { return nil }
        let peerMoves = peerChallenge.moveNames.compactMap { catalog.move(named: $0) }
        // The peer's Pokémon may know fewer than four usable moves.
        guard !peerMoves.isEmpty, peerMoves.count == peerChallenge.moveNames.count,
              peerMoves.count <= selection.loadoutSize
        else { return .invalidPeerLoadout }
        return .launch(makeBattle(Match(
            role: role,
            fighter: member.owned,
            fighterSpecies: member.species,
            selfSummary: PokemonSummary(pokemon: member.species, level: member.owned.level),
            selfMoves: selection.selectedMoves,
            peerSummary: peerChallenge.pokemon,
            peerMoves: peerMoves,
            selfBag: ownBag,
            peerBag: peerChallenge.bag
        )))
    }
}
