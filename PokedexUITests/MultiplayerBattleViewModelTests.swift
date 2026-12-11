import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Multiplayer battle view model")
struct MultiplayerBattleViewModelTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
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

    @Test("Asking for a rematch alone waits for the other player")
    func rematchWaits() async throws {
        let (hostLink, guestLink) = FakeMessaging.pair()
        let host = viewModel(role: .host, messaging: hostLink, stats: Fixtures.glassCannon)
        let guest = viewModel(role: .guest, messaging: guestLink, stats: Fixtures.glassCannon)
        await host.prepare()
        await guest.prepare()
        try await playUntilWinner(host, guest)

        #expect(host.canRestart)
        await host.restart()

        guard case .rematch? = hostLink.sent.last else {
            Issue.record("Expected a rematch request, sent \(hostLink.sent)")
            return
        }
        #expect(!host.canRestart, "Already asked")
        #expect(host.stage.winner != nil, "Still the finished battle")
        try await waitUntil { guest.stage.log.last?.kind == .prompt }
        #expect(guest.canRestart, "The guest can accept")
    }

    @Test("A rematch starts on both devices once both ask, from the opening state")
    func rematch() async throws {
        let (hostLink, guestLink) = FakeMessaging.pair()
        let host = viewModel(role: .host, messaging: hostLink, stats: Fixtures.glassCannon)
        let guest = viewModel(role: .guest, messaging: guestLink, stats: Fixtures.glassCannon)
        await host.prepare()
        await guest.prepare()
        try await playUntilWinner(host, guest)

        await host.restart()
        try await waitUntil { guest.stage.log.last?.kind == .prompt }
        await guest.restart()
        try await waitUntil { host.stage.winner == nil && guest.stage.winner == nil }

        for viewModel in [host, guest] {
            let state = try #require(viewModel.stage.state)
            #expect(state.player.currentHP == state.player.maxHP)
            #expect(state.opponent.currentHP == state.opponent.maxHP)
            #expect(viewModel.canAct)
        }

        // Turn numbers start over too: a round plays out normally.
        await host.perform(.move(tackle))
        await guest.perform(.move(tackle))
        try await waitUntil {
            host.stage.state?.opponent.currentHP != host.stage.state?.opponent.maxHP
                && guest.stage.state?.opponent.currentHP != guest.stage.state?.opponent.maxHP
        }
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

    @Test("An item used in Versus leaves the saved bag")
    func usesItems() async throws {
        let saved = BagStore(modelContext: container.mainContext)
        saved.add("x-attack", count: 2)
        let hostBag = saved.battleBag()
        let (hostLink, guestLink) = FakeMessaging.pair()
        let host = viewModel(role: .host, messaging: hostLink, selfBag: hostBag, bag: saved)
        let guest = viewModel(role: .guest, messaging: guestLink, peerBag: hostBag)
        await host.prepare()
        await guest.prepare()

        await host.perform(.item(try #require(BattleItem.named("x-attack"))))
        await guest.perform(.move(tackle))
        try await waitUntil { host.canAct && guest.canAct }

        #expect(saved.count(of: "x-attack") == 1)
    }

    @Test("Versus gives the winner experience and prize money for the loser's own level, and the loser nothing")
    func versusRewards() async throws {
        let context = container.mainContext
        let eevee = Fixtures.pokemon(id: 133, name: "Eevee", growthRateName: "medium", in: context)
        let pidgey = Fixtures.pokemon(id: 16, name: "Pidgey", growthRateName: "medium", in: context)
        pidgey.baseExperience = 50
        eevee.baseExperience = 65
        let store = OwnedPokemonStore(modelContext: context)
        let wallet = BagStore(modelContext: context)
        let rewards = BattleRewards(store: store, wallet: wallet, bag: wallet, evolutions: FixedEvolution())
        let hostFighter = store.addPokemon(eevee, level: 12)
        let guestFighter = store.addPokemon(pidgey, level: 9)
        let (hostLink, guestLink) = FakeMessaging.pair()
        let host = viewModel(
            role: .host, messaging: hostLink, stats: Fixtures.glassCannon,
            prize: BattlePrize(fighter: hostFighter, fighterSpecies: eevee, opponentSpecies: pidgey, opponentLevel: 9, rewards: rewards)
        )
        let guest = viewModel(
            role: .guest, messaging: guestLink, stats: Fixtures.glassCannon,
            prize: BattlePrize(fighter: guestFighter, fighterSpecies: pidgey, opponentSpecies: eevee, opponentLevel: 12, rewards: rewards)
        )
        await host.prepare()
        await guest.prepare()
        try await playUntilWinner(host, guest)
        try await waitUntil { host.canRestart && guest.canRestart }

        let (winner, loser, loserLevel) = host.stage.winner == .player ? (host, guest, 9) : (guest, host, 12)
        let reward = try #require(winner.reward)
        #expect(reward.experience > 0)
        #expect(reward.money == PrizeMoney.forWin(over: loserLevel))
        #expect(loser.reward == nil)
        #expect(wallet.money == reward.money, "Only the winner's prize")
    }
}

// MARK: - Private functions

private extension MultiplayerBattleViewModelTests {
    func viewModel(
        role: PeerBattle.Role,
        messaging: FakeMessaging,
        catalog: StubCatalog = StubCatalog(),
        stats: [String: Int] = Fixtures.statLookup,
        selfBag: BattleBag = .empty,
        peerBag: BattleBag = .empty,
        bag: (any BagStoring)? = nil,
        prize: BattlePrize? = nil
    ) -> MultiplayerBattleViewModel {
        let eevee = Fixtures.summary(id: 133, name: "Eevee", stats: stats)
        let pidgey = Fixtures.summary(id: 16, name: "Pidgey", stats: stats)
        let (me, peer) = role == .host ? (eevee, pidgey) : (pidgey, eevee)
        return MultiplayerBattleViewModel(
            role: role,
            selfSummary: me,
            selfMoves: [tackle],
            peerSummary: peer,
            peerMoves: [tackle],
            selfBag: selfBag,
            peerBag: peerBag,
            multipeer: messaging,
            services: .test(catalog: catalog),
            bag: bag,
            prize: prize
        )
    }

    /// Plays rounds of Tackle until both devices show a winner.
    func playUntilWinner(_ host: MultiplayerBattleViewModel, _ guest: MultiplayerBattleViewModel) async throws {
        for _ in 0..<10 where host.stage.winner == nil {
            await host.perform(.move(tackle))
            await guest.perform(.move(tackle))
            try await waitUntil {
                (host.stage.winner != nil && guest.stage.winner != nil) || (host.canAct && guest.canAct)
            }
        }
        try #require(host.stage.winner != nil && guest.stage.winner != nil)
    }
}
