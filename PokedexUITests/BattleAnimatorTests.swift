import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Battle animator")
struct BattleAnimatorTests {
    let animator = BattleAnimator(timing: .instant)

    @Test("A hit shakes its target and shows the damage")
    func hit() async {
        await animator.play(.damaged(.opponent, amount: 12, effectiveness: 1, crit: false))

        #expect(animator.opponentCues.shakeTick == 1)
        #expect(animator.opponentCues.damageAmount == 12)
        #expect(animator.opponentCues.damageTick == 1)
        #expect(animator.playerCues == SideCues())
    }

    @Test("A move with no effect neither shakes nor shows damage")
    func noEffect() async {
        await animator.play(.damaged(.opponent, amount: 0, effectiveness: 0, crit: false))
        #expect(animator.opponentCues == SideCues())
    }

    @Test("Recoil shakes the attacker; burn and poison only show the damage")
    func selfDamage() async {
        await animator.play(.recoil(.player, amount: 5))
        await animator.play(.statusTick(.opponent, .burn, amount: 7))

        #expect(animator.playerCues.shakeTick == 1)
        #expect(animator.playerCues.damageAmount == 5)
        #expect(animator.opponentCues.shakeTick == 0)
        #expect(animator.opponentCues.damageAmount == 7)
    }

    @Test("An attack lunges and comes back")
    func attack() async {
        await animator.play(.used(.player, moveName: "tackle"))
        #expect(animator.attackingSide == nil)
    }

    @Test("Fainting marks the side")
    func faint() async {
        await animator.play(.fainted(.opponent))
        #expect(animator.faintedSide == .opponent)
    }

    @Test("A potion lands on the user's own Pokémon and wiggles it")
    func potion() async {
        await animator.play(.usedItem(.opponent, itemName: "hyper-potion"))

        #expect(animator.opponentCues.wiggleTick == 1)
        #expect(animator.thrownItem == nil)
        #expect(animator.capturedSide == nil)
    }

    @Test("A Poké Ball pulls the opponent in and stays for the shakes")
    func ball() async throws {
        await animator.play(.usedItem(.player, itemName: "poke-ball"))
        await animator.play(.ballShook(.opponent, count: 3))

        let ball = try #require(animator.thrownItem)
        #expect(ball.from == .player)
        #expect(ball.to == .opponent)
        #expect(animator.capturedSide == .opponent)
        #expect(animator.ballShakeTick == 3)
    }

    @Test("Breaking free lets the Pokémon out and the ball goes")
    func breakFree() async {
        await animator.play(.usedItem(.player, itemName: "poke-ball"))
        await animator.play(.brokeFree(.opponent))

        #expect(animator.capturedSide == nil)
        #expect(animator.thrownItem == nil)
    }

    @Test("Events with nothing to animate change nothing")
    func nothingToAnimate() async {
        await animator.play(.healed(.player, amount: 20))
        await animator.play(.statChanged(.opponent, stat: "attack", delta: 1))

        #expect(animator.playerCues == SideCues())
        #expect(animator.opponentCues == SideCues())
    }

    @Test("A reset clears the battle's cues but keeps the tick counters")
    func reset() async {
        await animator.playEntrance()
        await animator.play(.damaged(.opponent, amount: 12, effectiveness: 1, crit: false))
        await animator.play(.fainted(.opponent))
        animator.reset()

        #expect(!animator.hasEntered)
        #expect(animator.faintedSide == nil)
        #expect(animator.opponentCues.damageAmount == nil)
        #expect(animator.opponentCues.shakeTick == 1, "Resetting a tick would fire its effect")
    }
}
