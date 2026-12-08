import SwiftUI
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Battle animator")
struct BattleAnimatorTests {
    let animator = BattleAnimator(timing: .instant)

    @Test("A hit shakes its target, flashes it red once and shows the damage")
    func hit() async {
        await animator.play(.damaged(.opponent, amount: 12, effectiveness: 1, crit: false))

        #expect(animator.opponentCues.shakeTick == 1)
        #expect(animator.opponentCues.damageFlashTick == 1)
        #expect(animator.opponentCues.damageFlashColor == Color.pokedexRed)
        #expect(animator.opponentCues.flashTick == 0, "Not the status flash")
        #expect(animator.opponentCues.popup?.text == "-12")
        #expect(animator.opponentCues.popupTick == 1)
        #expect(animator.playerCues == SideCues())
    }

    @Test("A move with no effect neither shakes nor shows damage")
    func noEffect() async {
        await animator.play(.damaged(.opponent, amount: 0, effectiveness: 0, crit: false))
        #expect(animator.opponentCues == SideCues())
    }

    @Test("Recoil shakes the attacker red; burn and poison flash in their own color")
    func selfDamage() async {
        await animator.play(.recoil(.player, amount: 5))
        await animator.play(.statusTick(.opponent, .burn, amount: 7))

        #expect(animator.playerCues.shakeTick == 1)
        #expect(animator.playerCues.popup?.text == "-5")
        #expect(animator.opponentCues.shakeTick == 0)
        #expect(animator.opponentCues.popup?.text == "-7")
        #expect(animator.playerCues.damageFlashTick == 1, "Every lost HP flashes")
        #expect(animator.playerCues.damageFlashColor == Color.pokedexRed)
        #expect(animator.opponentCues.damageFlashTick == 1)
        #expect(animator.opponentCues.damageFlashColor == Status.burn.color)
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

    @Test("A potion lands on the user's own Pokémon and flashes it")
    func potion() async {
        await animator.play(.usedItem(.opponent, itemName: "hyper-potion"))

        #expect(animator.opponentCues.itemTick == 1)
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

    @Test("A heal floats up in green")
    func heal() async {
        await animator.play(.healed(.player, amount: 20))

        #expect(animator.playerCues.popup == SpritePopup(text: "+20", color: .green))
        #expect(animator.playerCues.shakeTick == 0)
    }

    @Test("A stat change floats up its size, green for a rise and red for a drop")
    func statChange() async {
        await animator.play(.statChanged(.player, stat: "attack", delta: 2))
        await animator.play(.statChanged(.opponent, stat: "defense", delta: -1))

        #expect(animator.playerCues.popup?.text.hasPrefix("+2 ") == true)
        #expect(animator.playerCues.popup?.color == .green)
        #expect(animator.opponentCues.popup?.text.hasPrefix("-1 ") == true)
        #expect(animator.opponentCues.popup?.color == Color.pokedexRed)
    }

    @Test("A status that lands flashes the sprite in its color")
    func statusFlash() async {
        await animator.play(.statusApplied(.opponent, .burn))

        #expect(animator.opponentCues.flashColor == Status.burn.color)
        #expect(animator.opponentCues.flashTick == 1)
    }

    @Test("Events with nothing to animate change nothing")
    func nothingToAnimate() async {
        await animator.play(.missed(.player))
        await animator.play(.statusCured(.opponent, .poison))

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
        #expect(animator.opponentCues.popup == nil)
        #expect(animator.opponentCues.shakeTick == 1, "Resetting a tick would fire its effect")
    }
}
