import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Multiplayer handshake")
struct MultiplayerHandshakeTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let bag = FakeBag()
    let moves = ["tackle", "scratch", "pound", "headbutt"].map { Fixtures.move($0) }
    let peerPayload = ChallengePayload(
        pokemon: Fixtures.summary(id: 16, name: "Pidgey"),
        moveNames: ["tackle", "pound"],
        bag: BattleBag(["potion": 2])
    )

    @Test("Picking a Pokémon offers its learned moves with the carried ones selected")
    func carriedSelected() throws {
        let handshake = handshake(messaging: FakeMessaging(role: .host))
        let member = try eevee()
        handshake.select(member)

        #expect(handshake.selection.selectionOrder == member.owned.carriedMoves)
        #expect(handshake.selection.isFull)
    }

    @Test("Sends nothing until the loadout is full")
    func needsFullLoadout() throws {
        let messaging = FakeMessaging(role: .host)
        let handshake = handshake(messaging: messaging)
        handshake.select(try eevee())
        handshake.selection.toggle(moves[0])

        #expect(handshake.submit() == nil)
        #expect(messaging.sent.isEmpty)
    }

    @Test("The host proposes with its loadout, bag and own level, saves the moves as carried, then waits")
    func hostProposes() throws {
        let messaging = FakeMessaging(role: .host)
        bag.bag = BattleBag(["hyper-potion": 1])
        let member = try eevee()
        let carried = member.owned.carriedMoves
        let first = try #require(moves.first { $0.name == carried.first })
        let handshake = handshake(messaging: messaging)
        handshake.select(member)
        handshake.selection.toggle(first)
        handshake.selection.toggle(first)

        #expect(isWaiting(handshake.submit()))
        guard case .challengeProposed(let payload)? = messaging.sent.first else {
            Issue.record("Expected a proposal, sent \(messaging.sent)")
            return
        }
        let order = Array(carried.dropFirst()) + [first.name]
        #expect(payload.moveNames == order)
        #expect(payload.bag.counts == ["hyper-potion": 1])
        #expect(payload.pokemon.level == 5)
        #expect(member.owned.carriedMoves == order)
    }

    @Test("The guest accepts instead of proposing")
    func guestAccepts() throws {
        let messaging = FakeMessaging(role: .guest)
        let handshake = try readyHandshake(messaging: messaging)
        _ = handshake.submit()

        guard case .challengeAccepted? = messaging.sent.first else {
            Issue.record("Expected an acceptance, sent \(messaging.sent)")
            return
        }
    }

    @Test("Launches once both loadouts are in, whichever comes first", arguments: [true, false])
    func launches(peerFirst: Bool) throws {
        let launched = LaunchRecorder()
        let handshake = try readyHandshake(messaging: FakeMessaging(role: .host)) { launched.match = $0 }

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
        #expect(match.fighter.speciesID == 133)
        #expect(match.selfMoves.map(\.name) == match.fighter.carriedMoves)
        #expect(match.peerMoves.map(\.name) == ["tackle", "pound"])
        #expect(match.peerBag.counts == ["potion": 2])
    }

    @Test("Rejects a peer loadout with a move this device doesn't know")
    func rejectsUnknownMoves() throws {
        let handshake = try readyHandshake(messaging: FakeMessaging(role: .host))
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
    func reset() throws {
        let handshake = try readyHandshake(messaging: FakeMessaging(role: .host))
        _ = handshake.submit()
        handshake.reset()

        #expect(handshake.selectedPokemon == nil)
        #expect(!handshake.ownChallengeSent)
        #expect(handshake.receive(peerPayload) == nil)
    }
}

// MARK: - Private functions

private extension MultiplayerHandshakeTests {
    var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }

    /// A level 5 Eevee of the player's that has learned all four moves.
    func eevee() throws -> TeamMember {
        let species = Fixtures.pokemon(
            id: 133, name: "Eevee", growthRateName: "medium",
            learnset: Learnset(moves.map { .init(move: $0.name, level: 1) }),
            in: container.mainContext
        )
        let owned = store.addPokemon(species, level: 5)
        let catalog = StubCatalog(allMoves: moves)
        return try #require(TeamMembers(species: SpeciesStore(modelContext: container.mainContext), catalog: catalog, rules: .standard).member(owned))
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
            bag: bag,
            store: store,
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

    /// Eevee picked with the four moves it carries.
    func readyHandshake(
        messaging: FakeMessaging,
        onLaunch: @escaping @MainActor (MultiplayerHandshake.Match) -> Void = { _ in }
    ) throws -> MultiplayerHandshake {
        let handshake = handshake(messaging: messaging, onLaunch: onLaunch)
        handshake.select(try eevee())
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
