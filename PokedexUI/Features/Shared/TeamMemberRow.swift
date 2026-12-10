import SwiftUI
import PokeBattleKit

/// One of the player's Pokémon as it would enter a battle: its sprite and
/// types beside its name, level, HP, experience and stats at its level.
/// A row in My team and the fighter picker.
struct TeamMemberRow: View {
    let member: TeamMember

    var body: some View {
        HStack(alignment: .center, spacing: DesignKit.Spacing.Primitive.s0) {
            SpriteImage(url: member.species.frontSprite, style: .plain)
                .frame(width: 120, height: 120)
                .overlay(alignment: .bottom) {
                    HStack(spacing: DesignKit.Spacing.Primitive.s4) {
                        ForEach(member.combatant.typeNames, id: \.self) { type in
                            Chip.type(type)
                        }
                    }
                }
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                HStack {
                    Text(member.combatant.name).font(.pixel14)
                    Spacer()
                    Text("battle.level \(member.owned.level)")
                        .font(.pixel12)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s12) {
                    hp
                    experience
                    stats
//                    moves
                }
            }
        }
        .padding(.vertical)
        .padding(.trailing)
        .background(Color.cardBackground)
        .contentShape(.rect)
    }

    /// Full: it's healed between battles.
    private var hp: some View {
        let maxHP = member.combatant.maxHP
        return Meter(value: Double(maxHP), total: Double(maxHP), tint: .hp(current: maxHP, max: maxHP)) {
            Text("teamMember.hp \(maxHP) \(maxHP)")
        }
    }

    /// Its total experience out of what the next level takes.
    private var experience: some View {
        let progress = member.owned.progress
        let next = progress.experience + progress.experienceToNextLevel
        return Meter(value: progress.progressToNextLevel, total: 1, tint: .cyan) {
            Text("teamMember.xp \(progress.experience) \(next)")
        }
    }

    /// Attack, Defense, Sp. Atk, Sp. Def and Speed at its level.
    private var stats: some View {
        let combatant = member.combatant
        let entries: [(LocalizedStringKey, Int)] = [
            ("stat.short.attack", combatant.attack),
            ("stat.short.defense", combatant.defense),
            ("stat.short.specialAttack", combatant.specialAttack),
            ("stat.short.specialDefense", combatant.specialDefense),
            ("stat.short.speed", combatant.speed),
        ]
        return HStack(spacing: DesignKit.Spacing.Primitive.s12) {
            ForEach(entries.indices, id: \.self) { index in
                let (label, value) = entries[index]
                HStack(spacing: DesignKit.Spacing.Primitive.s2) {
                    Text(label)
                        .foregroundStyle(.secondary)
                    Text(value, format: .number)
                }
            }
        }
        .font(.pixel9)
    }

    /// The moves it carries, in their types' colors.
    private var moves: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s4) {
            ForEach(member.moves, id: \.name) { move in
                Chip(move.displayName, style: .custom(background: TypeColor.color(for: move.typeName)))
            }
        }
    }
}
