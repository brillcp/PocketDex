import Foundation
import Observation

/// The lobby's nearby trainers and its invitations, both ways: who's
/// around, who this device invited, and the invitation waiting for an
/// answer. `MultiplayerSetupViewModel` owns one and passes it the
/// discovery events; the connection itself stays with the lobby.
@MainActor
@Observable
final class NearbyTrainers {
    private let discovery: any PeerDiscovering

    /// Trainers advertising nearby, in the order they were found.
    var peers: [PeerHandle] = []
    /// The trainer this device invited, until the invitation is answered.
    var invitedPeer: PeerHandle?
    /// An invitation from another trainer, waiting for an answer.
    var pendingInvitation: PendingInvitation?

    init(discovery: any PeerDiscovering) {
        self.discovery = discovery
    }
}

// MARK: - Public functions

extension NearbyTrainers {
    /// Drives the invitation alert. Dismissing clears the invitation.
    var isShowingInvitation: Bool {
        get { pendingInvitation != nil }
        set { if !newValue { pendingInvitation = nil } }
    }

    /// Start advertising and browsing, with an empty list.
    func start() {
        peers = []
        discovery.startDiscovery()
    }

    /// Stop advertising and browsing.
    func stop() {
        discovery.stopDiscovery()
    }

    func invite(_ peer: PeerHandle) {
        invitedPeer = peer
        discovery.invite(peer)
    }

    func acceptInvitation() {
        discovery.acceptInvitation()
        pendingInvitation = nil
    }

    func declineInvitation() {
        discovery.declineInvitation()
        pendingInvitation = nil
    }

    /// Takes the discovery events (a trainer found or lost, an invitation
    /// received). Returns `false` for any other event, so the caller
    /// handles it.
    func handle(_ event: MultipeerEvent) -> Bool {
        switch event {
        case .peerFound(let peer):
            if !peers.contains(peer) { peers.append(peer) }
        case .peerLost(let peer):
            peers.removeAll { $0 == peer }
        case .invitationReceived(let peerName):
            pendingInvitation = PendingInvitation(peerName: peerName)
        default:
            return false
        }
        return true
    }

    /// Forget the list and the sent invitation, once connected or when
    /// going back to the lobby.
    func clear() {
        peers = []
        invitedPeer = nil
    }
}
