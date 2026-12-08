import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Multiplayer handshake")
struct MultiplayerHandshakeTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let trainer = FakeTrainer()
    let moves = ["tackle", "scratch", "pound", "headbutt"].map { Fixtures.move($0) }
    let peerPayload = ChallengePayload(
        pokemon: Fixtures.summary(id: 16, name: "Pidgey"),
        moveNames: ["tackle", "pound"],
        bag: BattleBag(["potion": 2])
    )

    @Test("Sends nothing until the loadout is full")
    func needsFullLoadout() {
        let messaging = FakeMessaging(role: .host)
        let handshake = handshake(messaging: messaging)
        handshake.select(eevee())

        #expect(handshake.submit() == nil)
        #expect(messaging.sent.isEmpty)
    }

    @Test("The host proposes with its loadout and bag, then waits")
    func hostProposes() throws {
        let messaging = FakeMessaging(role: .host)
        trainer.bag = BattleBag(["hyper-potion": 1])
        let handshake = readyHandshake(messaging: messaging)

        #expect(isWaiting(handshake.submit()))
        guard case .challengeProposed(let payload)? = messaging.sent.first else {
            Issue.record("Expected a proposal, sent \(messaging.sent)")
            return
        }
        #expect(payload.moveNames == moves.map(\.name))
        #expect(payload.bag.counts == ["hyper-potion": 1])
    }

    @Test("The guest accepts instead of proposing")
    func guestAccepts() {
        let messaging = FakeMessaging(role: .guest)
        let handshake = readyHandshake(messaging: messaging)
        _ = handshake.submit()

        guard case .challengeAccepted? = messaging.sent.first else {
            Issue.record("Expected an acceptance, sent \(messaging.sent)")
            return
        }
    }

    @Test("Launches once both loadouts are in, whichever comes first", arguments: [true, false])
    func launches(peerFirst: Bool) throws {
        let launched = LaunchRecorder()
        let handshake = readyHandshake(messaging: FakeMessaging(role: .host)) { launched.match = $0 }

        let outcome: MultiplayerHandshake.Outcome?
        if peerFirst {
            #expect(handshake.receive(peerPayload) == nil, "Ours isn't sent yet")
            outcome = handshake.submit()
        } else {
            #expect(isWaiting(handshake.submit()))
            outcome = handshake.receive(peerPayload)
        }

        guard case .launch? = outcome else {
            Issue.record("Expected a launch, got \(String(describing: outcome))")
            return
        }
        let match = try #require(launched.match)
        #expect(match.role == .host)
        #expect(match.selfMoves.map(\.name) == moves.map(\.name))
        #expect(match.peerMoves.map(\.name) == ["tackle", "pound"])
        #expect(match.peerBag.counts == ["potion": 2])
    }

    @Test("Rejects a peer loadout with a move this device doesn't know")
    func rejectsUnknownMoves() {
        let handshake = readyHandshake(messaging: FakeMessaging(role: .host))
        _ = handshake.submit()
        let unknown = ChallengePayload(
            pokemon: Fixtures.summary(id: 16, name: "Pidgey"),
            moveNames: ["tackle", "not-a-move"],
            bag: .empty
        )

        guard case .invalidPeerLoadout? = handshake.receive(unknown) else {
            Issue.record("Expected the loadout to be rejected")
            return
        }
    }

    @Test("Reset forgets both loadouts")
    func reset() {
        let handshake = readyHandshake(messaging: FakeMessaging(role: .host))
        _ = handshake.submit()
        handshake.reset()

        #expect(handshake.selectedPokemon == nil)
        #expect(!handshake.ownChallengeSent)
        #expect(handshake.receive(peerPayload) == nil)
    }
}

// MARK: - Private functions

private extension MultiplayerHandshakeTests {
    func eevee() -> Pokemon {
        Fixtures.pokemon(id: 133, name: "Eevee", moveNames: moves.map(\.name), in: container.mainContext)
    }

    func handshake(
        messaging: FakeMessaging,
        onLaunch: @escaping @MainActor (MultiplayerHandshake.Match) -> Void = { _ in }
    ) -> MultiplayerHandshake {
        let catalog = StubCatalog(allMoves: moves)
        return MultiplayerHandshake(
            multipeer: messaging,
            catalog: catalog,
            movePools: MovePoolBuilder(catalog: catalog, baseForms: NoBaseForms()),
            trainer: trainer,
            makeBattle: { match in
                onLaunch(match)
                return MultiplayerBattleViewModel(
                    role: match.role,
                    selfSummary: match.selfSummary,
                    selfMoves: match.selfMoves,
                    peerSummary: match.peerSummary,
                    peerMoves: match.peerMoves,
                    selfBag: match.selfBag,
                    peerBag: match.peerBag,
                    multipeer: messaging,
                    services: .test(catalog: catalog)
                )
            }
        )
    }

    /// Eevee picked with all four moves, in the catalogue's order.
    func readyHandshake(
        messaging: FakeMessaging,
        onLaunch: @escaping @MainActor (MultiplayerHandshake.Match) -> Void = { _ in }
    ) -> MultiplayerHandshake {
        let handshake = handshake(messaging: messaging, onLaunch: onLaunch)
        handshake.select(eevee())
        for move in moves {
            handshake.selection.toggle(move)
        }
        return handshake
    }

    func isWaiting(_ outcome: MultiplayerHandshake.Outcome?) -> Bool {
        if case .waiting? = outcome { return true }
        return false
    }
}

/// The match the handshake launched a battle with.
@MainActor
private final class LaunchRecorder {
    var match: MultiplayerHandshake.Match?
}
