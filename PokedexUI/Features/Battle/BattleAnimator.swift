import SwiftUI
import PokeBattleKit

/// Per-side animation cue bundle.
///
/// The `...Tick` counters are triggers, not values: bumping one fires a
/// one-shot effect even when the same value repeats. `shakeTick` animates
/// `ShakeEffect` through one full wave and drives hit haptics; `popupTick`
/// gives each `FloatingValuePopup` (damage, a heal, a stat change) a fresh
/// identity so it replays; `itemTick` flashes the sprite white when an
/// item lands on it (no haptics); `damageFlashTick` flashes the sprite
/// once in `damageFlashColor` when it loses HP (red for a hit or recoil, the
/// status's color for burn or poison damage); `flashTick` flashes it twice in `flashColor`,
/// the color of a status that lands.
struct SideCues: Equatable {
    var shakeTick: Int = 0
    var itemTick: Int = 0
    var popup: SpritePopup?
    var popupTick: Int = 0
    var damageFlashColor: Color?
    var damageFlashTick: Int = 0
    var flashColor: Color?
    var flashTick: Int = 0
    var color: Color?
}

/// A label floating up from a sprite: "-42", "+20", "+1 ATK".
struct SpritePopup: Equatable {
    let text: String
    let color: Color
}

/// How long the battle's animations take. The animator waits these out
/// between events and the views animate with the same values, so the two
/// stay in step. Springs and keyframe flashes keep their own shape; the
/// waits after them cover it. A value, so tests can play a battle with
/// ``instant``.
struct BattleTiming: Equatable, Sendable {
    /// The pause after each event's animation, so the log can be read.
    var betweenEvents: Duration = .milliseconds(650)
    var beforeWinnerCry: Duration = .milliseconds(350)
    var entranceDelay: Duration = .milliseconds(250)
    var attackLunge: Duration = .milliseconds(110)
    var hit: Duration = .milliseconds(250)
    var faint: Duration = .milliseconds(450)
    /// An item's flight from the trainer to its target.
    var throwFlight: Duration = .milliseconds(550)
    /// Margin after the flight before the item takes effect.
    var throwSettle: Duration = .milliseconds(50)
    /// One frame: a thrown item is drawn at its start before it flies.
    var frame: Duration = .milliseconds(16)
    /// An item's flash on the Pokémon it lands on.
    var itemFlash: Duration = .milliseconds(450)
    /// A Pokémon shrinking into a Poké Ball.
    var capture: Duration = .milliseconds(250)
    /// One wobble of a resting Poké Ball.
    var ballShake: Duration = .milliseconds(450)
    /// A ball that doesn't move at all.
    var ballStill: Duration = .milliseconds(300)
    var breakFree: Duration = .milliseconds(300)

    /// The battle screen's timing.
    static let standard = BattleTiming()

    /// No waits at all: events play straight through, for tests.
    static let instant = BattleTiming(
        betweenEvents: .zero, beforeWinnerCry: .zero, entranceDelay: .zero, attackLunge: .zero,
        hit: .zero, faint: .zero, throwFlight: .zero, throwSettle: .zero, frame: .zero,
        itemFlash: .zero, capture: .zero, ballShake: .zero, ballStill: .zero, breakFree: .zero
    )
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
    /// How long each animation is waited out.
    let timing: BattleTiming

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

    init(timing: BattleTiming = .standard) {
        self.timing = timing
    }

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
        playerCues.popup = nil
        opponentCues.popup = nil
    }

    func playEntrance() async {
        try? await Task.sleep(for: timing.entranceDelay)
        withAnimation(DesignKit.Animation.Primitive.spring60d75) {
            hasEntered = true
        }
    }

    func playAttack(side: Side) async {
        withAnimation(.easeOut(duration: timing.attackLunge.seconds)) { attackingSide = side }
        try? await Task.sleep(for: timing.attackLunge)
        withAnimation(DesignKit.Animation.Primitive.spring18d40) { attackingSide = nil }
    }

    func playHit(side: Side, amount: Int, effectiveness: Double) async {
        if effectiveness > 0, amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: timing.hit)
    }

    func playRecoil(side: Side, amount: Int) async {
        if amount > 0 {
            mutateCues(side) { $0.shakeTick += 1 }
        }
        try? await Task.sleep(for: timing.hit)
    }

    func playFaint(side: Side) async {
        withAnimation(.easeIn(duration: timing.faint.seconds)) { faintedSide = side }
        try? await Task.sleep(for: timing.faint)
    }

    /// An item thrown by `side`'s trainer at its target (the item's
    /// `target`: its own Pokémon, or the opponent for a Poké Ball). An
    /// item for its own Pokémon flashes it white; a Poké Ball pulls the
    /// opponent in and stays, for the shakes.
    func playItemThrow(side: Side, itemName: String) async {
        let item = BattleItem.named(itemName)
        let target = item?.targetSide(whenUsedBy: side) ?? side
        thrownItem = ThrownItem(itemName: itemName, from: side, to: target)
        try? await Task.sleep(for: timing.throwFlight + timing.throwSettle)
        if item?.isPokeBall == true {
            withAnimation(.easeOut(duration: timing.capture.seconds)) { capturedSide = target }
            try? await Task.sleep(for: timing.capture)
        } else {
            withAnimation(DesignKit.Animation.Primitive.easeOut20) { thrownItem = nil }
            mutateCues(target) { $0.itemTick += 1 }
            try? await Task.sleep(for: timing.itemFlash)
        }
    }

    /// The resting ball wobbles `count` times.
    func playBallShakes(_ count: Int) async {
        guard count > 0 else {
            try? await Task.sleep(for: timing.ballStill)
            return
        }
        for _ in 0..<count {
            ballShakeTick += 1
            try? await Task.sleep(for: timing.ballShake)
        }
    }

    /// The Pokémon pops back out and the ball is gone.
    func playBreakFree() async {
        withAnimation(.easeOut(duration: timing.breakFree.seconds)) {
            capturedSide = nil
            thrownItem = nil
        }
        try? await Task.sleep(for: timing.breakFree)
    }

    /// The damage floats up and the sprite flashes once in `flashColor`:
    /// red for a hit, the status's color for burn or poison damage.
    func postDamage(side: Side, amount: Int, flashColor: Color = Color.pokedexRed) {
        guard amount > 0 else { return }
        postPopup(SpritePopup(text: "-\(amount.pixelFormatted)", color: Color.pokedexRed), on: side)
        mutateCues(side) {
            $0.damageFlashColor = flashColor
            $0.damageFlashTick += 1
        }
    }

    func postHeal(side: Side, amount: Int) {
        guard amount > 0 else { return }
        postPopup(SpritePopup(text: "+\(amount.pixelFormatted)", color: .green), on: side)
    }

    /// "+150 XP" in green over the player's Pokémon, after a win or a catch.
    func postExperience(_ points: Int) {
        guard points > 0 else { return }
        postPopup(SpritePopup(text: Localized("battle.experiencePopup", points.pixelFormatted), color: .green), on: .player)
    }

    /// "+$100" in yellow over the player's Pokémon, after a win.
    func postMoney(_ amount: Int) {
        guard amount > 0 else { return }
        postPopup(SpritePopup(text: Localized("money.gained", amount.pixelFormatted), color: .yellow), on: .player)
    }

    /// "+1 ATK" in green for a rise, "-2 DEF" in red for a drop.
    func postStatChange(side: Side, stat: String, delta: Int) {
        guard delta != 0 else { return }
        let change = delta > 0 ? "+\(delta)" : "\(delta)"
        let color = delta > 0 ? Color.green : Color.pokedexRed
        postPopup(SpritePopup(text: "\(change) \(Localized("battle.stat.\(stat)"))", color: color), on: side)
    }

    func postPopup(_ popup: SpritePopup, on side: Side) {
        mutateCues(side) {
            $0.popup = popup
            $0.popupTick += 1
        }
    }

    func flash(_ color: Color, on side: Side) {
        mutateCues(side) {
            $0.flashColor = color
            $0.flashTick += 1
        }
    }

    /// Route a `Event` to the matching animation cue. Events that only add
    /// a log line (misses, a status ticking, ...) no-op here.
    func play(_ event: Event) async {
        switch event {
        case .used(let side, _):
            await playAttack(side: side)
        case .damaged(let side, let amount, let effectiveness, _):
            postDamage(side: side, amount: amount)
            await playHit(side: side, amount: amount, effectiveness: effectiveness)
        case .statusTick(let side, let status, let amount):
            postDamage(side: side, amount: amount, flashColor: status.color)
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
        case .healed(let side, let amount):
            postHeal(side: side, amount: amount)
        case .statChanged(let side, let stat, let delta):
            postStatChange(side: side, stat: stat, delta: delta)
        case .statusApplied(let side, let status):
            flash(status.color, on: side)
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
