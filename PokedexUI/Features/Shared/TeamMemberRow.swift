import SwiftUI
import PokeBattleKit

/// One of the player's Pokémon as it would enter a battle: its sprite and
/// types beside its name, level, HP, experience and stats at its level.
/// A row in My team and the fighter picker.
struct TeamMemberRow: View {
    let member: TeamMember
    /// Flashes the sprite white twice per bump: an item was used on it.
    var itemFlashTick: Int = 0

    var body: some View {
        HStack(alignment: .center, spacing: DesignKit.Spacing.Primitive.s0) {
            SpriteImage(url: member.species.frontSprite, style: .plain)
                .frame(width: 120, height: 120)
                .itemFlash(trigger: itemFlashTick)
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
                    condition
                    Spacer()
                    Text("battle.level \(member.progress.level)")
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

    /// What it kept from its last battle: fainted, or its status. Blurs
    /// away when healed.
    private var condition: some View {
        let combatant = member.combatant
        return Group {
            if combatant.isFainted {
                Chip("teamMember.fainted", style: .danger)
                    .transition(.blurReplace)
            } else if combatant.status != .none {
                Chip(combatant.status.displayName, style: .custom(background: combatant.status.color.opacity(0.4), foreground: combatant.status.color))
                    .transition(.blurReplace)
            }
        }
        .animation(DesignKit.Animation.Primitive.easeInOut25, value: combatant.isFainted)
        .animation(DesignKit.Animation.Primitive.easeInOut25, value: combatant.status)
    }

    /// What it has left from its last battle. A change, such as healing
    /// at the Pokémon Center or with an item, fills or drains the bar and
    /// counts the number.
    private var hp: some View {
        let current = member.combatant.currentHP
        let maxHP = member.combatant.maxHP
        return Meter(value: Double(current), total: Double(maxHP), tint: .hp(current: current, max: maxHP)) {
            Text("teamMember.hp \(current.pixelFormatted) \(maxHP.pixelFormatted)")
                .contentTransition(.numericText(value: Double(current)))
        }
        .animation(DesignKit.Animation.Primitive.easeOut120, value: current)
    }

    /// The experience gained in this level out of what the level takes, as
    /// the bar shows it.
    private var experience: some View {
        let progress = member.progress
        let levelStart = progress.rate.experience(forLevel: progress.level)
        let gained = progress.experience - levelStart
        let needed = gained + progress.experienceToNextLevel
        return Meter(value: progress.progressToNextLevel, total: 1, tint: .cyan) {
            Text("teamMember.xp \(gained.pixelFormatted) \(needed.pixelFormatted)")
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
