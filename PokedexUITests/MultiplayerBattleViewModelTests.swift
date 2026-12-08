import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Multiplayer battle view model")
struct MultiplayerBattleViewModelTests {
    let tackle = Fixtures.move("tackle")

    @Test("Can't start without the type chart")
    func needsTypeChart() {
        let viewModel = viewModel(role: .host, messaging: FakeMessaging(role: .host), catalog: StubCatalog(typeChart: nil))
        #expect(viewModel.stage.errorMessage != nil)
        #expect(!viewModel.canAct)
    }

    @Test("Committing sends the move and waits for the peer")
    func commits() async throws {
        let messaging = FakeMessaging(role: .host)
        let viewModel = viewModel(role: .host, messaging: messaging)
        await viewModel.perform(.move(tackle))

        guard case .turn(.moveCommitted(let name, let turn))? = messaging.sent.last else {
            Issue.record("Expected a committed move, sent \(messaging.sent)")
            return
        }
        #expect(name == "tackle")
        #expect(turn == 1)
        #expect(!viewModel.canAct, "Already committed this turn")
        #expect(viewModel.stage.log.last?.kind == .prompt)
    }

    @Test("Both devices play the same round, each from its own side")
    func playsRound() async throws {
        let (hostLink, guestLink) = FakeMessaging.pair()
        let host = viewModel(role: .host, messaging: hostLink)
        let guest = viewModel(role: .guest, messaging: guestLink)
        await host.prepare()
        await guest.prepare()

        await host.perform(.move(tackle))
        await guest.perform(.move(tackle))
        try await waitUntil {
            host.canAct && guest.canAct
                && host.stage.state?.opponent.currentHP != host.stage.state?.opponent.maxHP
                && guest.stage.state?.opponent.currentHP != guest.stage.state?.opponent.maxHP
        }

        let hostState = try #require(host.stage.state)
        let guestState = try #require(guest.stage.state)
        #expect(hostState.player.currentHP == guestState.opponent.currentHP)
        #expect(hostState.opponent.currentHP == guestState.player.currentHP)
    }

    @Test("The peer leaving mid-battle shows an error")
    func peerLeaves() async throws {
        let messaging = FakeMessaging(role: .guest)
        let viewModel = viewModel(role: .guest, messaging: messaging)
        await viewModel.prepare()

        messaging.deliver(.message(.disconnect))
        try await waitUntil { viewModel.stage.errorMessage != nil }
        #expect(!viewModel.canAct)
    }
}

// MARK: - Private functions

private extension MultiplayerBattleViewModelTests {
    func viewModel(
        role: PeerBattle.Role,
        messaging: FakeMessaging,
        catalog: StubCatalog = StubCatalog()
    ) -> MultiplayerBattleViewModel {
        let (me, peer) = role == .host
            ? (Fixtures.summary(id: 133, name: "Eevee"), Fixtures.summary(id: 16, name: "Pidgey"))
            : (Fixtures.summary(id: 16, name: "Pidgey"), Fixtures.summary(id: 133, name: "Eevee"))
        return MultiplayerBattleViewModel(
            role: role,
            selfSummary: me,
            selfMoves: [tackle],
            peerSummary: peer,
            peerMoves: [tackle],
            selfBag: .empty,
            peerBag: .empty,
            multipeer: messaging,
            services: .test(catalog: catalog)
        )
    }
}
