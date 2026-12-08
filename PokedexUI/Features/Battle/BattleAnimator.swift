import SwiftUI
import PokeBattleKit

/// Per-side animation cue bundle.
///
/// The `...Tick` counters are triggers, not values: bumping one fires a
/// one-shot effect even when the same amount repeats. `shakeTick` animates
/// `ShakeEffect` through one full wave and drives hit haptics; `damageTick`
/// gives each damage `FloatingValuePopup` a fresh identity so it replays;
/// `wiggleTick` wiggles the sprite when an item lands on it (no haptics).
struct SideCues: Equatable {
    var shakeTick: Int = 0
    var wiggleTick: Int = 0
    var damageAmount: Int?
    var damageTick: Int = 0
    var color: Color?
}

/// Owns all animation cues the battle UI reads.
///
/// Kept separate from the battle state so the view models can drive
/// presentation (who's lunging, who fainted, sprite tint) without touching
/// the engine's `BattleState`. Each `play...` method sets a cue and then
/// sleeps for roughly the animation's length, so the view model's `await`
/// sequences events one after another.
@MainActor
@Observable
final class BattleAnimator {
    var attackingSide: Side?
    var faintedSide: Side?
    var hasEntered: Bool = false
    var playerCues:   SideCues = SideCues()
    var opponentCues: SideCues = SideCues()
    var attackTick: Int = 0
    /// The item flying to (or, for a Poké Ball, resting on) a combatant.
    var thrownItem: ThrownItem?
    /// The side pulled into a Poké Ball; its sprite is hidden.
    var capturedSide: Side?
    /// Wobbles the resting Poké Ball once per bump.
    var ballShakeTick: Int = 0

    /// How long a thrown item takes to land.
    static let throwDuration: Duration = .milliseconds(550)

    func cues(for side: Side) -> SideCues {
        side == .player ? playerCues : opponentCues
    }

    func mutateCues(_ side: Side, _ body: (inout SideCues) -> Void) {
        switch side {
        case .player:   body(&playerCues)
        case .opponent: body(&opponentCues)
        }
    }

    /// Clear the sprite cues back to their pre-battle values, for a rematch.
    /// Tick counters are left alone (resetting them would fire their
    /// effects and haptics) and sprite colors are kept.
    func reset() {
        attackingSide = nil
        faintedSide = nil
        hasEntered = false
        thrownItem = nil
        capturedSide = nil
        playerCues.damageAmount = nil
        opponentCues.damageAmount = nil
    }

    func playEntrance() async {
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(DesignKit.Animation.Primitive.spring60d75) {
            hasEntered = true
        }
    }

    func playAttack(side: Side) async {
        withAnimation(DesignKit.Animation.Primitive.easeOut10) { attackingSide = side }
        try? await Task.sleep(for: .milliseconds(110))
        withAnimation(DesignKit.Animation.Primitive.spring18d40) { attackingSide = nil }
    }

    func playHit(side: Side, amount: Int, effectiveness: Double) async {
        if effectiveness > 0, amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: .milliseconds(250))
    }

    func playRecoil(side: Side, amount: Int) async {
        if amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: .milliseconds(250))
    }

    func playFaint(side: Side) async {
        withAnimation(DesignKit.Animation.Primitive.easeIn50) { faintedSide = side }
        try? await Task.sleep(for: .milliseconds(450))
    }

    /// An item thrown from `side`'s trainer: onto its own Pokémon (which
    /// then wiggles), or for a Poké Ball onto the opponent, which is pulled
    /// into the ball.
    func playItemThrow(side: Side, itemName: String) async {
        let isBall = BattleItem.named(itemName)?.isBall == true
        let target = isBall ? side.opposite : side
        thrownItem = ThrownItem(itemName: itemName, isBall: isBall, from: side, to: target)
        try? await Task.sleep(for: Self.throwDuration + .milliseconds(50))
        if isBall {
            withAnimation(DesignKit.Animation.Primitive.easeOut25) { capturedSide = target }
            try? await Task.sleep(for: .milliseconds(350))
        } else {
            withAnimation(DesignKit.Animation.Primitive.easeOut20) { thrownItem = nil }
            mutateCues(target) { $0.wiggleTick += 1 }
            try? await Task.sleep(for: .milliseconds(450))
        }
    }

    /// The resting ball wobbles `count` times.
    func playBallShakes(_ count: Int) async {
        guard count > 0 else {
            try? await Task.sleep(for: .milliseconds(300))
            return
        }
        for _ in 0..<count {
            ballShakeTick += 1
            try? await Task.sleep(for: .milliseconds(600))
        }
    }

    /// The Pokémon pops back out and the ball is gone.
    func playBreakFree() async {
        withAnimation(DesignKit.Animation.Primitive.spring35d50) {
            capturedSide = nil
            thrownItem = nil
        }
        try? await Task.sleep(for: .milliseconds(300))
    }

    func postDamage(side: Side, amount: Int) {
        guard amount > 0 else { return }
        mutateCues(side) {
            $0.damageAmount = amount
            $0.damageTick += 1
        }
    }

    /// Route a `Event` to the matching animation cue. Events that
    /// don't drive a sprite/HUD change (status text, etc.) no-op here.
    func play(_ event: Event) async {
        switch event {
        case .used(let side, _):
            await playAttack(side: side)
        case .damaged(let side, let amount, let effectiveness, _):
            await playHit(side: side, amount: amount, effectiveness: effectiveness)
        case .recoil(let side, let amount):
            await playRecoil(side: side, amount: amount)
        case .fainted(let side):
            await playFaint(side: side)
        case .usedItem(let side, let itemName):
            await playItemThrow(side: side, itemName: itemName)
        case .ballShook(_, let count):
            await playBallShakes(count)
        case .brokeFree:
            await playBreakFree()
        default:
            break
        }
    }
}

/// An item on its way from a trainer to a combatant. A fresh `id` per
/// throw, so its view replays the throw.
struct ThrownItem: Equatable, Identifiable {
    let id = UUID()
    /// PokeAPI name, for the sprite.
    let itemName: String
    /// A Poké Ball, thrown by the Pokémon at the opponent.
    let isBall: Bool
    /// The side whose trainer threw it.
    let from: Side
    /// The combatant it lands on.
    let to: Side
}
