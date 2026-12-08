import PokeBattleKit

/// The AI's debug log: one line per decision, printed in debug builds only.
/// Every line is built by `line(for:)`, so the wording lives in one place
/// and can be tested.
enum AIDebugLog {
    /// A decision worth a log line.
    enum Entry {
        /// The opponent's move this turn; `adjustedFrom` is the heuristic's
        /// pick when the final check replaced it.
        case move(turn: Int, difficulty: Difficulty, attacker: Combatant, defender: Combatant, pick: String, adjustedFrom: String?)
        /// The opponent used an item from its bag instead of a move.
        case item(BattleItem, user: Combatant, difficulty: Difficulty)
        /// The fighter picked to face `opponent`.
        case fighter(Candidate, against: Candidate, winChance: Double)
        /// The 4 moves picked for `fighter`.
        case loadout([Move], fighter: Combatant, opponent: Combatant, difficulty: Difficulty)
        /// What each side carries into a battle.
        case bags(BattleState)
    }

    /// Prints `entry` with an "[AI]" prefix. Release builds don't even
    /// build the entry.
    @inline(__always)
    static func log(_ entry: @autoclosure () -> Entry) {
        #if DEBUG
        print("[AI] \(line(for: entry()))")
        #endif
    }

    static func line(for entry: Entry) -> String {
        switch entry {
        case .move(let turn, let difficulty, let attacker, let defender, let pick, let adjustedFrom):
            let adjusted = adjustedFrom.map { " (adjusted from \($0))" } ?? ""
            return "Turn \(turn) (\(difficulty)): \(attacker.name) \(hpPercent(attacker))% vs \(defender.name) \(hpPercent(defender))% -> \(pick)\(adjusted)"
        case .item(let item, let user, let difficulty):
            let status = user.status == .none ? "" : " \(user.status.displayName)"
            return "Item (\(difficulty)): \(user.name) \(user.currentHP)/\(user.maxHP) HP\(status) -> \(item.name)"
        case .fighter(let pick, let opponent, let winChance):
            return "Fighter vs \(opponent.name) (\(Int(opponent.strength))): \(pick.name) (\(Int(pick.strength))), predicted win chance \(Int(winChance * 100))%"
        case .loadout(let moves, let fighter, let opponent, let difficulty):
            return "Loadout for \(fighter.name) vs \(opponent.name) (\(difficulty)): \(moves.map(\.name).joined(separator: ", "))"
        case .bags(let state):
            let limit = state.itemUseLimit.map { "\($0)" } ?? "none"
            return "Bags: player \(bagContents(state.playerBag)), opponent \(bagContents(state.opponentBag)), limit \(limit)"
        }
    }
}

// MARK: - Private functions

private extension AIDebugLog {
    static func hpPercent(_ combatant: Combatant) -> Int {
        Int(Double(combatant.currentHP) / Double(max(1, combatant.maxHP)) * 100)
    }

    /// "full-restore x1, hyper-potion x1", sorted so the line is stable;
    /// "empty" for no items.
    static func bagContents(_ bag: BattleBag) -> String {
        guard !bag.counts.isEmpty else { return "empty" }
        return bag.counts.sorted { $0.key < $1.key }.map { "\($0.key) x\($0.value)" }.joined(separator: ", ")
    }
}
