import SwiftUI
import SwiftData

/// Sheet for choosing which of your Pokémon to send out against a wild one.
///
/// "Battle" on a Pokémon's page means "I want to battle this one", so the
/// opponent is fixed and the player picks one of their own Pokémon. Each
/// is a row with as much as it would bring to the battle: HP, level and
/// experience, types, stats and carried moves. Choosing one pushes the
/// loadout screen.
struct FighterPickerView: View {
    let onStart: (BattleLaunch) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: FighterPickerViewModel
    @Query(sort: \OwnedPokemon.caughtAt) private var owned: [OwnedPokemon]

    init(viewModel: FighterPickerViewModel, onStart: @escaping (BattleLaunch) -> Void) {
        self.viewModel = viewModel
        self.onStart = onStart
    }

    var body: some View {
        NavigationStack {
            list
                .foregroundStyle(.white)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel, action: dismiss.callAsFunction)
                    }
                }
                .applyPokedexStyling(title: "fighterPicker.title", navColor: .darkGrey)
                .onChange(of: OwnedKey(owned), initial: true) {
                    viewModel.update(owned: owned)
                }
                .sensoryFeedback(.impact(weight: .light), trigger: viewModel.chosen)
                .navigationDestination(item: $viewModel.chosen) { fighter in
                    BattleLoadoutView(viewModel: viewModel.setupViewModel(for: fighter)) { launch in
                        dismiss()
                        onStart(launch)
                    }
                }
        }
    }
}

// MARK: - Private
private extension FighterPickerView {
    /// Changes when a Pokémon is added, gains experience, evolves or
    /// changes its carried moves, so the rows follow.
    struct OwnedKey: Equatable {
        let rows: [String]

        init(_ owned: [OwnedPokemon]) {
            rows = owned.map { "\($0.id)-\($0.speciesID)-\($0.experience)-\($0.carriedMoves)" }
        }
    }

    /// One row per Pokémon, with what it would bring to the battle.
    var list: some View {
        ScrollView {
            LazyVStack(spacing: GridLayout.two.spacing) {
                ForEach(viewModel.fighters) { fighter in
                    Button {
                        viewModel.chosen = fighter
                    } label: {
                        FighterRow(fighter: fighter)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// One of the player's Pokémon as it would enter the battle: its sprite
/// beside its name, level, HP and experience, then its types, its stats
/// at its level and the moves it carries.
private struct FighterRow: View {
    let fighter: FighterPickerViewModel.Fighter

    var body: some View {
        HStack(alignment: .center, spacing: DesignKit.Spacing.Primitive.s0) {
            SpriteImage(url: fighter.species.frontSprite, style: .plain)
                .frame(width: 120, height: 120)
                .overlay(alignment: .bottom) {
                    HStack(spacing: DesignKit.Spacing.Primitive.s4) {
                        ForEach(fighter.combatant.typeNames, id: \.self) { type in
                            Chip.type(type)
                        }
                    }
                }
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                HStack {
                    Text(fighter.combatant.name).font(.pixel14)
                    Spacer()
                    Text("battle.level \(fighter.owned.level)")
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
        let maxHP = fighter.combatant.maxHP
        return Meter(value: Double(maxHP), total: Double(maxHP), tint: .hp(current: maxHP, max: maxHP)) {
            Text("fighterPicker.hp \(maxHP) \(maxHP)")
        }
    }

    /// Its total experience out of what the next level takes.
    private var experience: some View {
        let progress = fighter.owned.progress
        let next = progress.experience + progress.experienceToNextLevel
        return Meter(value: progress.progressToNextLevel, total: 1, tint: .cyan) {
            Text("fighterPicker.xp \(progress.experience) \(next)")
        }
    }

    /// Attack, Defense, Sp. Atk, Sp. Def and Speed at its level.
    private var stats: some View {
        let combatant = fighter.combatant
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
            ForEach(fighter.moves, id: \.name) { move in
                Chip(move.displayName, style: .custom(background: TypeColor.color(for: move.typeName)))
            }
        }
    }
}
