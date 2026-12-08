import Foundation
import Testing
@testable import PokedexUI

@MainActor
@Suite("Nearby trainers")
struct NearbyTrainersTests {
    let discovery = FakeDiscovery()
    let ash = PeerHandle(id: UUID(), name: "Ash")
    let misty = PeerHandle(id: UUID(), name: "Misty")

    @Test("Lists trainers as they're found and lost, once each")
    func list() {
        let nearby = NearbyTrainers(discovery: discovery)
        #expect(nearby.handle(.peerFound(ash)))
        #expect(nearby.handle(.peerFound(misty)))
        #expect(nearby.handle(.peerFound(ash)))
        #expect(nearby.peers == [ash, misty])

        #expect(nearby.handle(.peerLost(ash)))
        #expect(nearby.peers == [misty])
    }

    @Test("Starting empties the list and starts discovery")
    func start() {
        let nearby = NearbyTrainers(discovery: discovery)
        _ = nearby.handle(.peerFound(ash))
        nearby.start()
        nearby.stop()

        #expect(nearby.peers.isEmpty)
        #expect(discovery.calls == ["start", "stop"])
    }

    @Test("Inviting remembers who, until cleared")
    func invite() {
        let nearby = NearbyTrainers(discovery: discovery)
        _ = nearby.handle(.peerFound(ash))
        nearby.invite(ash)
        #expect(nearby.invitedPeer == ash)
        #expect(discovery.calls == ["invite Ash"])

        nearby.clear()
        #expect(nearby.invitedPeer == nil)
        #expect(nearby.peers.isEmpty)
    }

    @Test("An invitation waits for an answer", arguments: [true, false])
    func invitation(accept: Bool) {
        let nearby = NearbyTrainers(discovery: discovery)
        #expect(nearby.handle(.invitationReceived(peerName: "Brock")))
        #expect(nearby.pendingInvitation?.peerName == "Brock")
        #expect(nearby.isShowingInvitation)

        if accept { nearby.acceptInvitation() } else { nearby.declineInvitation() }
        #expect(nearby.pendingInvitation == nil)
        #expect(discovery.calls == [accept ? "accept" : "decline"])
    }

    @Test("Leaves connection events to the lobby")
    func ignoresConnection() {
        let nearby = NearbyTrainers(discovery: discovery)
        #expect(!nearby.handle(.peerConnected(ash)))
        #expect(!nearby.handle(.peerDisconnected(ash)))
    }
}

/// Records what the lobby asked of discovery.
@MainActor
final class FakeDiscovery: PeerDiscovering {
    private(set) var calls: [String] = []

    func startDiscovery() { calls.append("start") }
    func stopDiscovery() { calls.append("stop") }
    func invite(_ peer: PeerHandle) { calls.append("invite \(peer.name)") }
    func acceptInvitation() { calls.append("accept") }
    func declineInvitation() { calls.append("decline") }
}
