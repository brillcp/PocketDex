import SwiftUI
import SwiftData

/// Pokemon detail screen with stats, evolution, weaknesses, and battle entry.
///
/// Navigation out of the screen (evolutions, type lists, battles) is
/// item-driven local state, so the same view works inside any parent
/// `NavigationStack`: the compact pokedex stack, the regular-width detail
/// column, search, my team, and type lists.
struct PokemonDetailView: View {
    @Environment(\.viewModels) private var viewModels
    @Environment(\.colorScheme) private var colorScheme

    @State private var viewModel: PokemonDetailViewModel
    /// "Battle" challenges a wild one of this Pokémon; the sheet picks which
    /// of the player's Pokémon fights it.
    @State private var showFighterPicker = false
    @State private var battleLaunch: BattleLaunch?
    @State private var evolutionTarget: Pokemon?
    @State private var selectedType: String?
    /// Written on every scroll frame; only `DetailSpriteBackdrop` reads it
    /// (through a binding), so the rest of the body isn't re-evaluated.
    @State private var spriteBlur: CGFloat = 0

    init(viewModel: PokemonDetailViewModel) {
        self.viewModel = viewModel
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                Spacer().frame(height: 320)
                loadedContent(pokemon: viewModel.pokemon)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, offset in
            // No blur for the first 160pt, then ramp up to a 12pt cap.
            spriteBlur = min(12, max(0, (offset - 160) / 12))
        }
        .background {
            DetailSpriteBackdrop(
                sprite: viewModel.sprite,
                blurRadius: $spriteBlur
            )
        }
        .background {
            MeshGradientBackground(color: viewModel.color ?? .darkGrey)
                .ignoresSafeArea()
        }
        .scrollIndicators(.hidden)
        .task(id: SpriteColorKey(id: viewModel.pokemon.id, colorScheme: colorScheme)) {
            await viewModel.loadSpritesAndColor(colorScheme: colorScheme)
        }
        .task(id: viewModel.pokemon.evolutionChainId) {
            await viewModel.loadEvolutionChain()
        }
        .sheet(isPresented: $showFighterPicker) {
            FighterPickerView(
                viewModel: viewModels.fighterPicker(against: viewModel.pokemon.pokemon)
            ) { launch in
                showFighterPicker = false
                battleLaunch = launch
            }
        }
        .navigationDestination(item: $battleLaunch) { launch in
            BattleView(viewModel: launch.viewModel, conclusion: launch.viewModel, restocking: launch.viewModel, leave: leaveBattle)
        }
        .navigationDestination(item: $selectedType) { typeName in
            TypePokemonListView(typeName: typeName)
        }
        .pokemonDetailDestination(item: $evolutionTarget)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: viewModel.toggleFavorite) {
                    Image(systemName: viewModel.isFavorite ? DesignKit.Icon.favorite : DesignKit.Icon.notFavorite)
                        .foregroundStyle(textColor)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
        }
        .applyPokedexStyling(
            title: "\(viewModel.pokemon.name) #\(viewModel.pokemon.id)",
            navColor: .clear,
            titleColor: textColor,
            background: nil
        )
    }
}

// MARK: - Private
private extension PokemonDetailView {
    /// Pops the battle, and the results over it, back to this page.
    func leaveBattle() {
        battleLaunch = nil
    }

    var textColor: Color {
        viewModel.color?.isLight ?? false ? Color.darkGrey : .white
    }

    func loadedContent(pokemon: PokemonViewModel) -> some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s32) {
            actionButtons(pokemon: pokemon)
            SpeciesHeader(
                genus: pokemon.genus,
                generationLabel: pokemon.generationLabel,
                isLegendary: pokemon.isLegendary,
                isMythical: pokemon.isMythical,
                textColor: textColor
            )

            if let flavorText = pokemon.flavorText {
                DetailSection {
                    Text(flavorText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            DetailSection(title: "detail.section.data") {
                TypesRow(typeNames: pokemon.typeNames) { selectedType = $0 }
                DetailRow(title: "detail.height", subtitle: pokemon.height)
                DetailRow(title: "detail.weight", subtitle: pokemon.weight)

                if let habitat = pokemon.habitat {
                    DetailRow(title: "detail.habitat", subtitle: habitat)
                }
                DetailRow(title: "detail.capture", subtitle: pokemon.capturePercent)
                if pokemon.genderRate > 0 {
                    GenderRow(rate: pokemon.genderRate, textColor: textColor)
                }
            }

            DetailSection(title: "detail.section.typeChart") {
                WeaknessGridView(
                    typeNames: pokemon.typeNames,
                    typeChart: viewModel.typeChart,
                    textColor: textColor,
                    onSelectType: { selectedType = $0 }
                )
            }
            DetailSection(title: "detail.section.movesAbilities") {
                DetailRow(subtitle: pokemon.moves, axis: .vertical)
                DetailRow(subtitle: pokemon.abilities, axis: .vertical)
            }
            DetailSection(title: "detail.section.stats") {
                ForEach(pokemon.stats) { stat in
                    DetailRowStat(
                        title: stat.stat.name,
                        value: stat.baseStat,
                        textColor: textColor
                    )
                }
                HStack {
                    Text("detail.total")
                    Spacer()
                    Text(verbatim: pokemon.baseStatTotal.pixelFormatted)
                }
            }

            if viewModel.evolutionStages.count > 1 {
                DetailSection(title: "detail.section.evolution") {
                    EvolutionChainView(
                        stages: viewModel.evolutionStages,
                        textColor: textColor,
                        onSelect: navigateToEvolution
                    )
                }
            }
        }
        .padding(.bottom, DesignKit.Spacing.Primitive.s32)
        .foregroundStyle(textColor)
        .lineHeight(.loose)
        .font(.pixel14)
    }

    func navigateToEvolution(speciesId: Int) {
        guard speciesId != viewModel.pokemon.id else { return }
        evolutionTarget = viewModel.pokemonForEvolution(speciesId: speciesId)
    }

    func actionButtons(pokemon: PokemonViewModel) -> some View {
        HStack {
            if pokemon.latestCry != nil {
                DetailButton(icon: DesignKit.Icon.playCry) {
                    Task { await viewModel.playCry() }
                }
            }
            Spacer()
            SecondaryCapsuleButton(icon: DesignKit.Icon.battle, title: "detail.battle", color: textColor) {
                showFighterPicker = true
            }
        }
        .tint(textColor)
        .padding(.horizontal, DesignKit.Spacing.Primitive.s24)
    }
}

// MARK: - Sprite Backdrop

/// Large sprite behind the scroll content. Takes the blur as a binding so
/// only this view, not the whole detail body, re-evaluates on every scroll
/// frame: the parent body never reads `spriteBlur`, so it isn't a dependency
/// of the parent.
private struct DetailSpriteBackdrop: View {
    let sprite: Image?
    @Binding var blurRadius: CGFloat

    var body: some View {
        VStack {
            sprite?
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 320)
                .blur(radius: blurRadius)
            Spacer()
        }
    }
}

/// Reloads the sprite color when either the pokemon or the color scheme
/// changes.
private struct SpriteColorKey: Equatable {
    let id: Int
    let colorScheme: ColorScheme
}
