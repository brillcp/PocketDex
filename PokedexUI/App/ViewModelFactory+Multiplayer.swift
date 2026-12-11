import Foundation
import PokeBattleKit

// MARK: - Screens
extension ViewModelFactory {
    /// The multiplayer lobby, its handshake, and the battle the handshake
    /// launches once both loadouts are in.
    @MainActor
    func multiplayerSetup() -> MultiplayerSetupViewModel {
        let handshake = MultiplayerHandshake(
            multipeer: container.multipeerService,
            catalog: container.battleCatalog,
            movePools: movePools,
            bag: bag,
            store: owned,
            makeBattle: multiplayerBattle
        )
        return MultiplayerSetupViewModel(
            multipeer: container.multipeerService,
            nearby: NearbyTrainers(discovery: container.multipeerService),
            handshake: handshake,
            members: teamMembers
        )
    }

    @MainActor
    func multiplayerBattle(_ match: MultiplayerHandshake.Match) -> MultiplayerBattleViewModel {
        MultiplayerBattleViewModel(
            role: match.role,
            selfSummary: match.selfSummary,
            selfMoves: match.selfMoves,
            peerSummary: match.peerSummary,
            peerMoves: match.peerMoves,
            selfBag: match.selfBag,
            peerBag: match.peerBag,
            multipeer: container.multipeerService,
            services: container.battleServices,
            bag: bag,
            prize: species.species(id: match.peerSummary.id).map { peerSpecies in
                BattlePrize(
                    fighter: match.fighter,
                    fighterSpecies: match.fighterSpecies,
                    opponentSpecies: peerSpecies,
                    opponentLevel: match.peerSummary.level,
                    rewards: rewards
                )
            }
        )
    }
}
