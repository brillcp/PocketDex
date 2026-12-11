import SwiftUI
import PokeBattleKit

/// The results screen's reward animations, step by step, so the view only
/// draws what this holds: the experience bar fills (with a level-up: to
/// full, the level counting up with a "+1" each, then draining and filling
/// to where it is now), the prize money floats up as the balance counts
/// it in, the new moves come in one by one, and only then the buttons.
///
/// `pace` scales every wait and animation; tests set it to 0 to play the
/// whole sequence at once.
@MainActor
@Observable
final class BattleResultsSequence {
    private let reward: BattleReward
    private let pace: Double

    /// The level shown, counting up through the level-ups.
    private(set) var shownLevel: Int
    /// How full the experience bar is, 0...1.
    private(set) var barFraction: Double
    /// The prize money has floated up, so the balance includes it.
    private(set) var hasAddedMoney = false
    /// How many of the new moves are in.
    private(set) var shownMoveCount = 0
    /// Everything has played; the buttons can come in.
    private(set) var hasPlayedRewards = false
    /// "+1" over the level for each level gained.
    let levelPopups = FloatingPopupStack()
    /// "+$100" over the balance.
    let moneyPopups = FloatingPopupStack()

    init(reward: BattleReward, pace: Double = 1) {
        self.reward = reward
        self.pace = pace
        self.shownLevel = reward.before.level
        self.barFraction = reward.before.progressToNextLevel
    }
}

// MARK: - Public functions
extension BattleResultsSequence {
    /// The balance shown: before this battle's prize, then with it once it
    /// has floated up. `money` is the wallet, which already holds it.
    func balance(from money: Int) -> Int {
        hasAddedMoney ? money : max(0, money - reward.money)
    }

    /// Plays the experience, the prize money, then the first `moveCount`
    /// new moves, and then lets the buttons in.
    func play(moveCount: Int) async {
        await wait(0.4)
        if reward.levelledUp {
            await fill(to: 1)
            for level in (reward.before.level + 1)...reward.after.level {
                shownLevel = level
                levelPopups.show("+1", color: .green)
                await wait(0.45)
            }
            await fill(to: 0, duration: 0.35)
        }
        await fill(to: reward.after.progressToNextLevel)
        await showMoney()
        await revealMoves(upTo: moveCount)
        withAnimation(DesignKit.Animation.Primitive.snappy20) {
            hasPlayedRewards = true
        }
    }

    /// Brings in the new moves not shown yet, one after another, up to
    /// `count` (more come after an evolution).
    func revealMoves(upTo count: Int) async {
        while shownMoveCount < count {
            withAnimation(DesignKit.Animation.Primitive.snappy20) {
                shownMoveCount += 1
            }
            await wait(0.2)
        }
    }
}

// MARK: - Private functions
private extension BattleResultsSequence {
    /// Slides the bar to `end` and waits for it. Without a `duration`,
    /// longer fills take longer.
    func fill(to end: Double, duration: Double? = nil) async {
        let seconds = duration ?? 0.25 + abs(end - barFraction) * 0.9
        withAnimation(.easeOut(duration: seconds * pace)) {
            barFraction = end
        }
        await wait(seconds + 0.15)
    }

    /// "+$100" rising over the balance, for a win, as the balance counts up
    /// to include it.
    func showMoney() async {
        guard reward.money > 0 else { return }
        moneyPopups.show(Localized("money.gained", reward.money.pixelFormatted), color: .yellow)
        hasAddedMoney = true
        await wait(0.45)
    }

    /// Waits `seconds` at the sequence's pace.
    func wait(_ seconds: Double) async {
        guard pace > 0 else { return }
        try? await Task.sleep(for: .seconds(seconds * pace))
    }
}
