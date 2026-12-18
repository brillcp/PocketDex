import SwiftUI
import PokeBattleKit

/// The results screen's reward animations, step by step, so the view only
/// draws what this holds: a floating "+150 XP", then the experience bar
/// fills with this level's "XP 86 / 231" counting along (for each level
/// gained: to full, the level up with a "+1", then straight back to empty;
/// then to where it is now), the prize money floats up as the balance counts
/// it in, a caught Pokémon comes in, a dropped item comes in, the new moves come in one by one, and
/// only then the buttons.
///
/// `pace` scales every wait and animation; tests set it to 0 to play the
/// whole sequence at once.
@MainActor
@Observable
final class BattleResultsSequence {
    /// How far the rewards have played, in order. A step the reward doesn't
    /// have (no prize, no catch, no item) is skipped.
    enum Step: Int, Comparable {
        case experience
        /// The prize money has floated up, so the balance includes it.
        case money
        /// The Pokémon caught has come in.
        case caught
        /// The item a beaten wild Pokémon dropped has come in.
        case drop
        /// Everything has played; the buttons can come in.
        case done

        static func < (lhs: Step, rhs: Step) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    /// How long each step holds, in seconds at pace 1.
    private enum Beat {
        /// Before anything plays.
        static let start = 0.4
        /// After a popup ("+150 XP", "+1", "+$100") or a row rising in.
        static let step = 0.45
        /// Between new moves.
        static let move = 0.2
        /// The bar's fill: a base, more the further it goes, and a settle after.
        static let fillBase = 0.25
        static let fillPerBar = 0.9
        static let fillSettle = 0.15
    }

    private let reward: BattleReward
    private let pace: Double

    /// The experience shown for the level shown, as the bar fills: what it
    /// had gained in it, then with this battle's.
    private(set) var shownGained: Int
    /// What the level shown takes, from its start to the next.
    private(set) var shownNeeded: Int
    /// The level shown, counting up through the level-ups.
    private(set) var shownLevel: Int
    /// How full the experience bar is, 0...1.
    private(set) var barFraction: Double
    /// The latest step played.
    private(set) var step: Step = .experience
    /// How many of the new moves are in; more come after an evolution.
    private(set) var shownMoveCount = 0
    /// "+150 XP" over the experience.
    let experiencePopups = FloatingPopupStack()
    /// "+1" over the level for each level gained.
    let levelPopups = FloatingPopupStack()
    /// "+$100" over the balance.
    let moneyPopups = FloatingPopupStack()

    init(reward: BattleReward, pace: Double = 1) {
        self.reward = reward
        self.pace = pace
        self.shownGained = Self.gained(in: reward.before)
        self.shownNeeded = Self.needed(at: reward.before.level, rate: reward.before.rate)
        self.shownLevel = reward.before.level
        self.barFraction = reward.before.progressToNextLevel
    }
}

// MARK: - Public functions
extension BattleResultsSequence {
    /// The balance shown: before this battle's prize, then with it once it
    /// has floated up. `money` is the wallet, which already holds it.
    func balance(from money: Int) -> Int {
        hasReached(.money) ? money : max(0, money - reward.money)
    }

    /// Whether `step` has played.
    func hasReached(_ step: Step) -> Bool {
        self.step >= step
    }

    /// Plays the experience, the prize money, a catch, a dropped item, then
    /// the first `moveCount` new moves, and then lets the buttons in.
    func play(moveCount: Int) async {
        await wait(Beat.start)
        if reward.experience > 0 {
            await popUp(Localized("results.experienceGained", reward.experience.pixelFormatted), color: .green, on: experiencePopups)
        }
        if reward.levelledUp {
            for level in (reward.before.level + 1)...reward.after.level {
                shownGained = shownNeeded
                await fill(to: 1)
                shownLevel = level
                await popUp("+1", color: .green, on: levelPopups)
                startLevel(level)
            }
        }
        shownGained = Self.gained(in: reward.after)
        await fill(to: reward.after.progressToNextLevel)
        if reward.money > 0 {
            step = .money
            await popUp(Localized("money.gained", reward.money.pixelFormatted), color: .yellow, on: moneyPopups)
        }
        if reward.caught != nil {
            await reveal(.caught)
        }
        if reward.drop != nil {
            await reveal(.drop)
        }
        await revealMoves(upTo: moveCount)
        withAnimation(DesignKit.Animation.Primitive.snappy20) {
            step = .done
        }
    }

    /// Brings in the new moves not shown yet, one after another, up to
    /// `count` (more come after an evolution).
    func revealMoves(upTo count: Int) async {
        while shownMoveCount < count {
            withAnimation(DesignKit.Animation.Primitive.snappy20) {
                shownMoveCount += 1
            }
            await wait(Beat.move)
        }
    }

    /// What `progress` has gained since the start of its level.
    static func gained(in progress: LevelProgress) -> Int {
        progress.experience - progress.rate.experience(forLevel: progress.level)
    }

    /// What `level` takes, from its start to the next; 0 at the highest.
    static func needed(at level: Int, rate: GrowthRate) -> Int {
        guard level < GrowthRate.maxLevel else { return 0 }
        return rate.experience(forLevel: level + 1) - rate.experience(forLevel: level)
    }
}

// MARK: - Private functions
private extension BattleResultsSequence {
    /// Slides the bar to `end` and waits for it; longer fills take longer.
    func fill(to end: Double) async {
        let seconds = Beat.fillBase + abs(end - barFraction) * Beat.fillPerBar
        withAnimation(.easeOut(duration: seconds * pace)) {
            barFraction = end
        }
        await wait(seconds + Beat.fillSettle)
    }

    /// Empties the bar for `level` at once, no animation: it pops to 0.
    func startLevel(_ level: Int) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            barFraction = 0
            shownGained = 0
            shownNeeded = Self.needed(at: level, rate: reward.after.rate)
        }
    }

    /// `text` rising from `stack`, then a beat.
    func popUp(_ text: String, color: Color, on stack: FloatingPopupStack) async {
        stack.show(text, color: color)
        await wait(Beat.step)
    }

    /// Brings in the row `step` shows, then a beat.
    func reveal(_ step: Step) async {
        withAnimation(DesignKit.Animation.Primitive.snappy20) {
            self.step = step
        }
        await wait(Beat.step)
    }

    /// Waits `seconds` at the sequence's pace.
    func wait(_ seconds: Double) async {
        guard pace > 0 else { return }
        try? await Task.sleep(for: .seconds(seconds * pace))
    }
}
