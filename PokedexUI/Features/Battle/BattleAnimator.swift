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

/// How long the battle's animations take. The animator waits these out
/// between events and the views animate with the same values, so the two
/// stay in step.
enum BattleTiming {
    /// The pause after each event's animation, so the log can be read.
    static let betweenEvents: Duration = .milliseconds(650)
    static let beforeWinnerCry: Duration = .milliseconds(350)
    static let entranceDelay: Duration = .milliseconds(250)
    static let attackLunge: Duration = .milliseconds(110)
    static let hit: Duration = .milliseconds(250)
    static let faint: Duration = .milliseconds(450)
    /// An item's flight from the trainer to its target.
    static let throwFlight: Duration = .milliseconds(550)
    /// Margin after the flight before the item takes effect.
    static let throwSettle: Duration = .milliseconds(50)
    /// One frame: a thrown item is drawn at its start before it flies.
    static let frame: Duration = .milliseconds(16)
    static let itemWiggle: Duration = .milliseconds(450)
    /// A Pokémon shrinking into a Poké Ball.
    static let capture: Duration = .milliseconds(350)
    /// One wobble of a resting Poké Ball.
    static let ballShake: Duration = .milliseconds(600)
    /// A ball that doesn't move at all.
    static let ballStill: Duration = .milliseconds(300)
    static let breakFree: Duration = .milliseconds(300)
}

extension Duration {
    /// In seconds, for SwiftUI animation durations.
    var seconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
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
        try? await Task.sleep(for: BattleTiming.entranceDelay)
        withAnimation(DesignKit.Animation.Primitive.spring60d75) {
            hasEntered = true
        }
    }

    func playAttack(side: Side) async {
        withAnimation(DesignKit.Animation.Primitive.easeOut10) { attackingSide = side }
        try? await Task.sleep(for: BattleTiming.attackLunge)
        withAnimation(DesignKit.Animation.Primitive.spring18d40) { attackingSide = nil }
    }

    func playHit(side: Side, amount: Int, effectiveness: Double) async {
        if effectiveness > 0, amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: BattleTiming.hit)
    }

    func playRecoil(side: Side, amount: Int) async {
        if amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: BattleTiming.hit)
    }

    func playFaint(side: Side) async {
        withAnimation(DesignKit.Animation.Primitive.easeIn50) { faintedSide = side }
        try? await Task.sleep(for: BattleTiming.faint)
    }

    /// An item thrown by `side`'s trainer at its target (the item's
    /// `target`: its own Pokémon, or the opponent for a Poké Ball). An
    /// item for its own Pokémon makes it wiggle; a Poké Ball pulls the
    /// opponent in and stays, for the shakes.
    func playItemThrow(side: Side, itemName: String) async {
        let item = BattleItem.named(itemName)
        let target = item?.target == .opponent ? side.opposite : side
        thrownItem = ThrownItem(itemName: itemName, from: side, to: target)
        try? await Task.sleep(for: BattleTiming.throwFlight + BattleTiming.throwSettle)
        if item?.catchBonus != nil {
            withAnimation(DesignKit.Animation.Primitive.easeOut25) { capturedSide = target }
            try? await Task.sleep(for: BattleTiming.capture)
        } else {
            withAnimation(DesignKit.Animation.Primitive.easeOut20) { thrownItem = nil }
            mutateCues(target) { $0.wiggleTick += 1 }
            try? await Task.sleep(for: BattleTiming.itemWiggle)
        }
    }

    /// The resting ball wobbles `count` times.
    func playBallShakes(_ count: Int) async {
        guard count > 0 else {
            try? await Task.sleep(for: BattleTiming.ballStill)
            return
        }
        for _ in 0..<count {
            ballShakeTick += 1
            try? await Task.sleep(for: BattleTiming.ballShake)
        }
    }

    /// The Pokémon pops back out and the ball is gone.
    func playBreakFree() async {
        withAnimation(DesignKit.Animation.Primitive.spring35d50) {
            capturedSide = nil
            thrownItem = nil
        }
        try? await Task.sleep(for: BattleTiming.breakFree)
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
            postDamage(side: side, amount: amount)
            await playHit(side: side, amount: amount, effectiveness: effectiveness)
        case .statusTick(let side, _, let amount):
            postDamage(side: side, amount: amount)
        case .recoil(let side, let amount):
            postDamage(side: side, amount: amount)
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
    /// The side whose trainer threw it.
    let from: Side
    /// The combatant it lands on.
    let to: Side
}
