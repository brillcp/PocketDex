import SwiftUI
import SwiftData
import PokeBattleKit

/// Builds every screen's view model with exactly the services it needs.
///
/// The one place view models are wired to `AppContainer`, so views ask for
/// a view model (`viewModels.pokemonDetail(for:)`) instead of reaching into
/// the container for services. Reached through `Environment(\.viewModels)`.
struct ViewModelFactory: Sendable {
    let container: AppContainer
}

// MARK: - Screens
extension ViewModelFactory {
    @MainActor
    func pokedex() -> PokedexViewModel {
        PokedexViewModel(species: species, repository: container.repository)
    }

    @MainActor
    func items() -> ItemListViewModel {
        ItemListViewModel(store: itemStore, repository: container.repository)
    }

    /// The My team tab, and the screen for each team member it opens.
    @MainActor
    func myTeam() -> MyTeamViewModel {
        MyTeamViewModel(members: teamMembers, store: owned, makeMemberViewModel: teamMember)
    }

    @MainActor
    func teamMember(_ member: TeamMember) -> TeamMemberViewModel {
        TeamMemberViewModel(member: member, store: owned, bag: bag, catalog: container.battleCatalog, movePools: movePools)
    }

    @MainActor
    func starterPick() -> StarterPickViewModel {
        StarterPickViewModel(store: owned, bag: bag, wallet: bag)
    }

    @MainActor
    func search() -> SearchViewModel {
        SearchViewModel(repository: container.repository)
    }

    @MainActor
    func pokemonDetail(for pokemon: Pokemon) -> PokemonDetailViewModel {
        PokemonDetailViewModel(
            summary: pokemon,
            species: species,
            evolutionService: container.evolutionService,
            spriteLoader: container.spriteLoader,
            imageColorAnalyzer: container.imageColorAnalyzer,
            audioPlayer: container.audioPlayer,
            battleCatalog: container.battleCatalog,
            favorites: species
        )
    }

    /// The fighter picker for challenging a wild `opponent` with one of the
    /// player's Pokémon, and the loadout screen it pushes for the chosen
    /// fighter.
    @MainActor
    func fighterPicker(against opponent: Pokemon) -> FighterPickerViewModel {
        FighterPickerViewModel(
            opponent: opponent,
            members: teamMembers,
            makeSetup: { fighter in battleSetup(fighter: fighter, opponent: opponent) }
        )
    }

    @MainActor
    func battleSetup(fighter: FighterPickerViewModel.Fighter, opponent: Pokemon) -> BattleSetupViewModel {
        BattleSetupViewModel(
            fighter: fighter.owned,
            fighterSpecies: fighter.species,
            opponent: opponent,
            store: owned,
            wildLevels: WildLevels(evolutionService: container.evolutionService),
            catalog: container.battleCatalog,
            movePools: movePools,
            rules: container.battleRules
        )
    }

    /// A wild battle: the player's `fighter`, shown as `player`, against a
    /// wild `opponent` at `opponentLevel`.
    @MainActor
    func battle(
        fighter: OwnedPokemon,
        player: PokemonViewModel,
        opponent: PokemonViewModel,
        opponentLevel: Int,
        playerMoves: [Move],
        opponentMoves: [Move]
    ) -> BattleViewModel {
        BattleViewModel(
            fighter: fighter,
            player: player,
            opponent: opponent,
            opponentLevel: opponentLevel,
            playerMoves: playerMoves,
            opponentMoves: opponentMoves,
            playerBag: bag.battleBag(),
            wild: wildEncounter(with: opponent),
            difficulty: Self.wildDifficulty,
            aiService: container.battleAI,
            services: container.battleServices,
            store: owned,
            bag: bag,
            rewards: rewards
        )
    }

    /// The Poké Mart: buying and selling with the player's money.
    @MainActor
    func shop() -> Shop {
        Shop(bag: bag, wallet: bag, prices: itemStore)
    }

    /// What the player's Pokémon gained in a wild battle, and its evolution.
    @MainActor
    func battleResults(for reward: BattleReward) -> BattleResultsViewModel {
        BattleResultsViewModel(reward: reward, store: owned, catalog: container.battleCatalog)
    }

    /// The multiplayer lobby, its handshake, and the battle the handshake
    /// launches once both loadouts are in.
    @MainActor
    func multiplayerSetup() -> MultiplayerSetupViewModel {
        let handshake = MultiplayerHandshake(
            multipeer: container.multipeerService,
            catalog: container.battleCatalog,
            movePools: movePools,
            bag: bag,
            store: owned,
            makeBattle: multiplayerBattle
        )
        return MultiplayerSetupViewModel(
            multipeer: container.multipeerService,
            nearby: NearbyTrainers(discovery: container.multipeerService),
            handshake: handshake,
            members: teamMembers
        )
    }

    @MainActor
    func multiplayerBattle(_ match: MultiplayerHandshake.Match) -> MultiplayerBattleViewModel {
        MultiplayerBattleViewModel(
            role: match.role,
            selfSummary: match.selfSummary,
            selfMoves: match.selfMoves,
            peerSummary: match.peerSummary,
            peerMoves: match.peerMoves,
            selfBag: match.selfBag,
            peerBag: match.peerBag,
            multipeer: container.multipeerService,
            services: container.battleServices,
            bag: bag,
            prize: species.species(id: match.peerSummary.id).map { peerSpecies in
                BattlePrize(
                    fighter: match.fighter,
                    fighterSpecies: match.fighterSpecies,
                    opponentSpecies: peerSpecies,
                    opponentLevel: match.peerSummary.level,
                    rewards: rewards
                )
            }
        )
    }
}

// MARK: - Private
private extension ViewModelFactory {
    /// How the AI plays a wild Pokémon: well, but not always its best move,
    /// and without a bag.
    static let wildDifficulty: Difficulty = .fair

    /// The UI reads through the container's main context; the app installs
    /// the same container in the scene, so it's the views' `modelContext`.
    @MainActor
    var modelContext: ModelContext { container.modelContainer.mainContext }

    /// The player's bag and money.
    @MainActor
    var bag: BagStore { BagStore(modelContext: modelContext) }

    /// The Pokédex's species, with their favorite and caught flags.
    @MainActor
    var species: SpeciesStore { SpeciesStore(modelContext: modelContext) }

    /// The player's own Pokémon.
    @MainActor
    var owned: OwnedPokemonStore { OwnedPokemonStore(modelContext: modelContext) }

    /// The imported items and their prices.
    @MainActor
    var itemStore: ItemStore { ItemStore(modelContext: modelContext) }

    /// The wild encounter's conditions for Poké Balls: night is 20:00-06:00
    /// on the device clock (Dusk Ball), and a species caught before helps
    /// the Repeat Ball.
    @MainActor
    func wildEncounter(with opponent: PokemonViewModel) -> WildEncounter {
        let hour = Calendar.current.component(.hour, from: .now)
        return WildEncounter(isNight: hour < 6 || hour >= 20, caughtBefore: species.isCaught(opponent.id))
    }

    /// Experience and prize money after a battle, and the evolutions a
    /// level-up reaches.
    @MainActor
    var rewards: BattleRewards {
        BattleRewards(
            store: owned,
            wallet: bag,
            evolutions: LevelEvolutions(evolutionService: container.evolutionService, species: species)
        )
    }

    /// The player's Pokémon as team members, with the battle's rules and
    /// moves.
    @MainActor
    var teamMembers: TeamMembers {
        TeamMembers(species: species, catalog: container.battleCatalog, rules: container.battleRules)
    }

    @MainActor
    var movePools: MovePoolBuilder {
        MovePoolBuilder(catalog: container.battleCatalog, baseForms: SpeciesBaseForms(species: species))
    }
}
