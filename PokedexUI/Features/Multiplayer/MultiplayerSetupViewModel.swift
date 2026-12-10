import Foundation
import PokeBattleKit
import SwiftUI

/// Discrete states the multiplayer lobby moves through.
enum MultiplayerSetupPhase: Equatable {
    /// Advertising and browsing for nearby trainers.
    case discovering
    /// An invite was sent or accepted; waiting for the session to connect.
    case connecting
    /// Connected; choosing a Pokémon and moves in the picker sheet.
    case picking
    /// Own loadout sent; waiting for the peer's.
    case waitingForOpponent
    /// Both loadouts exchanged; the battle view model is being pushed.
    case launching
}

/// Composite payload the lobby hands back to the navigation host once both
/// peers have exchanged challenges and the battle view model is wired up.
struct MultiplayerLaunch: Identifiable, Hashable {
    let id = UUID()
    let viewModel: MultiplayerBattleViewModel

    static func == (lhs: MultiplayerLaunch, rhs: MultiplayerLaunch) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// Drives `MultiplayerSetupView`: the lobby. Owns the connection
/// lifecycle, errors, and pushing the battle. Nearby trainers and
/// invitations live in `nearby`, the fighter/move picking and challenge
/// exchange in `handshake`; this passes each its events and acts on the
/// handshake's outcome.
/// Roles come from the multipeer service (the device that accepted the
/// invite hosts).
@MainActor
@Observable
final class MultiplayerSetupViewModel {
    private let multipeer: any PeerMessaging
    private var listenTask: Task<Void, Never>?
    private var connectedPeerName: String?
    private var receivedBattleEnded: Bool = false
    private let members: TeamMembers

    let nearby: NearbyTrainers
    let handshake: MultiplayerHandshake

    var phase: MultiplayerSetupPhase = .discovering
    var showPicker: Bool = false
    var errorMessage: String?
    var launch: MultiplayerLaunch?

    init(multipeer: any PeerMessaging, nearby: NearbyTrainers, handshake: MultiplayerHandshake, members: TeamMembers) {
        self.multipeer = multipeer
        self.nearby = nearby
        self.handshake = handshake
        self.members = members
    }

    isolated deinit {
        listenTask?.cancel()
    }

    /// Begin listening for multipeer events, for the view model's lifetime
    /// (it keeps listening while a battle is pushed over the lobby, and
    /// `deinit` cancels it). Call from the view's `.task`; later calls are
    /// no-ops.
    func startListening() {
        guard listenTask == nil else { return }
        let stream = multipeer.events()
        listenTask = Task { [weak self] in
            for await event in stream {
                guard let self else { return }
                await self.handle(event)
            }
        }
    }
}

// MARK: - Lobby actions
extension MultiplayerSetupViewModel {
    /// Start advertising + browsing. Called when the battle tab appears.
    func startDiscovery() {
        guard phase == .discovering else { return }
        nearby.start()
    }

    /// Stop advertising + browsing. Called when the battle tab disappears.
    func stopDiscovery() {
        nearby.stop()
    }

    func invite(_ peer: PeerHandle) {
        nearby.invite(peer)
        phase = .connecting
    }

    func acceptInvitation() {
        nearby.acceptInvitation()
        phase = .connecting
    }

    /// Called when the picker sheet is dismissed without completing.
    func pickerDismissed() {
        guard phase != .launching, launch == nil else { return }
        multipeer.disconnect()
        resetSelection()
        phase = .discovering
        startDiscovery()
    }

    func dismissError() {
        errorMessage = nil
        if phase == .discovering {
            startDiscovery()
        }
    }

    /// Called when navigating back from a finished battle.
    func returnToLobby() {
        multipeer.disconnect()
        reset()
        startDiscovery()
    }

    /// The player's Pokémon to choose from, by Normal Rules: their own.
    func team(_ owned: [OwnedPokemon]) -> [TeamMember] {
        members.members(owned)
    }

    func select(_ member: TeamMember) {
        handshake.select(member)
        phase = .picking
    }

    /// Send the locally chosen loadout to the peer.
    func submitLoadout() {
        guard let outcome = handshake.submit() else { return }
        apply(outcome)
    }

    /// Derived from the `.battleEnded` turn message or launch VM's winner.
    var battleEnded: Bool { receivedBattleEnded || launch?.viewModel.stage.winner != nil }

    /// Drives the error alert. Dismissing clears the error message.
    var isShowingError: Bool {
        get { errorMessage != nil }
        set { if !newValue { errorMessage = nil } }
    }
}

// MARK: - Private
private extension MultiplayerSetupViewModel {
    func handle(_ event: MultipeerEvent) async {
        guard !nearby.handle(event) else { return }
        switch event {
        case .peerFound, .peerLost, .invitationReceived, .peerConnecting:
            break
        case .peerConnected(let peer):
            connectedPeerName = peer.name
            nearby.peers = []
            receivedBattleEnded = false
            showPicker = true
        case .peerDisconnected:
            if phase == .connecting {
                inviteDeclined()
            } else if phase != .discovering {
                connectionLost()
            }
        case .advertisingFailed(let error):
            errorMessage = error.localizedDescription
        case .browsingFailed(let error):
            errorMessage = error.localizedDescription
        case .message(let battleMessage):
            handleBattleMessage(battleMessage)
        }
    }

    func handleBattleMessage(_ message: BattleMessage<PokemonSummary>) {
        switch message {
        case .hello(let version, _, _):
            if version != MultipeerProtocol.version {
                multipeer.disconnect()
                endSession(showing: Localized("multiplayer.error.protocolVersion"))
            }
        case .challengeProposed(let payload), .challengeAccepted(let payload):
            if let outcome = handshake.receive(payload) { apply(outcome) }
        case .challengeDeclined:
            endSession(showing: Localized("multiplayer.challengeDeclined", peerName))
        case .disconnect:
            guard phase != .discovering else { return }
            connectionLost()
        case .turn(.battleEnded):
            receivedBattleEnded = true
        case .rematch:
            // The battle may start over; its own winner says whether it's
            // over until then.
            receivedBattleEnded = false
        case .turn:
            break
        }
    }

    /// Acts on a handshake step: wait, push the battle, or reject the
    /// peer's loadout.
    func apply(_ outcome: MultiplayerHandshake.Outcome) {
        switch outcome {
        case .waiting:
            phase = .waitingForOpponent
        case .launch(let viewModel):
            phase = .launching
            showPicker = false
            launch = MultiplayerLaunch(viewModel: viewModel)
        case .invalidPeerLoadout:
            endSession(showing: Localized("multiplayer.error.invalidLoadout"))
        }
    }

    /// Peer we invited declined (MC disconnected while connecting).
    func inviteDeclined() {
        let name = nearby.invitedPeer?.name ?? Localized("multiplayer.trainer")
        nearby.invitedPeer = nil
        phase = .discovering
        errorMessage = Localized("multiplayer.inviteDeclined", name)
        startDiscovery()
    }

    /// The peer left, or MC dropped, during picking, waiting, or battle.
    /// Says so unless the battle was already over.
    func connectionLost() {
        endSession(showing: battleEnded ? nil : Localized("multiplayer.canceled", peerName))
        startDiscovery()
    }

    /// Back to the lobby, closing the picker, with `message` shown if any.
    func endSession(showing message: String?) {
        if let message { errorMessage = message }
        showPicker = false
        reset()
    }

    /// The connected peer's name, for error messages.
    var peerName: String {
        connectedPeerName ?? Localized("multiplayer.opponent")
    }

    func reset() {
        phase = .discovering
        nearby.clear()
        resetSelection()
    }

    func resetSelection() {
        handshake.reset()
        connectedPeerName = nil
        launch = nil
    }
}
