![icon](https://github.com/user-attachments/assets/7d057934-8477-4afc-9c3f-e29973103a0b)

![swift](https://img.shields.io/badge/Swift-6-orange)
![release](https://img.shields.io/github/v/release/brillcp/PocketDex)
![platforms](https://img.shields.io/badge/Platforms-iOS%2026%2B-blue)
[![spm](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-green)](#dependencies-)
[![license](https://img.shields.io/github/license/brillcp/PocketDex)](/LICENSE)
![stars](https://img.shields.io/github/stars/brillcp/PocketDex?style=social)

# PocketDex+

PocketDex+ is a SwiftUI app built on top of the [PokeAPI](https://pokeapi.co), with a working turn-based Pokemon battle mode against a **simulation-tested rule-based AI**, a **catch-and-train progression** loop, and **local multiplayer** over MultipeerConnectivity. Pick a starter, meet wild Pokémon, catch them and level up your team, spend your prize money in the Market, browse the whole dex, or battle a friend nearby.

If you're a senior iOS engineer looking for a worked example of modern SwiftUI patterns (**Swift 6 strict concurrency**, actors, `@Observable`, SwiftData with a background `@ModelActor`, a rule-based battle AI checked by whole-Pokédex simulation, MultipeerConnectivity), or someone earlier in their iOS journey trying to see how these pieces fit together in a real app, hopefully there's something here for you. Every feature is small enough to read end-to-end, and the code is commented to explain *why* things are built the way they are: data flow, threading choices, and the non-obvious decisions.

Built by [Viktor Gidlöf](https://viktorgidlof.com). Contributions are welcome, see [CONTRIBUTING](CONTRIBUTING.md).

<img height="800" alt="Pokedex+" src="https://github.com/user-attachments/assets/c9f1df1d-bca8-40db-b57a-0059c7429c65" />

---

# How the game works 🕹

- **Starter**: the first time the app opens, once the Pokédex has loaded, you pick Bulbasaur, Charmander or Squirtle. You also get $3,000, five Poké Balls and three Potions (`StartingKit`).
- **Discover**: the whole Pokédex, always browsable, whether you've caught a Pokémon or not. Species you've caught carry a badge (dimmed once released). The grid size and sort are remembered between launches.
- **Wild battles**: "Battle" on any Pokémon's page meets it in the wild, at a level in its species' natural range. You send out one of your own Pokémon with the four moves it carries. See [Battle System](#battle-system-).
- **Catching**: throw a ball from your bag in a wild battle. The catch chance follows the games' formula (PokeBattleKit's `CatchCalculator`), with the balls' own bonuses: Great, Ultra and Master Balls, and Quick, Timer, Net, Nest, Dusk and Repeat Balls when their condition holds. A caught Pokémon joins My team.
- **My team**: every Pokémon you own, strongest first. A Pokémon's page lists every move it has learned, where you pick the four it carries, and is where you heal it or use an item on it ([HP and PP between battles](#hp-and-pp-between-battles)). You can release any Pokémon but the last one. Favorites and My bag open from the toolbar.
- **My bag**: the items you carry into every battle. Each side may use up to three items per battle, and each item you use, a thrown ball included, leaves the bag.
- **Progression**: wins, catches and draws give experience; Pokémon level up, learn moves and can evolve, and wins pay prize money and can drop items ([After a battle](#after-a-battle), [Money and the shop](#money-and-the-shop)).
- **Items**: PokeAPI's item catalogue by category. The Market, for buying and selling, opens from here, from My bag and from the bag in a wild battle.
- **Gym**: Versus with a nearby player, each with their own Pokémon at level 50 ([Local Multiplayer](#local-multiplayer-)).
- **Search**: find any Pokémon by name, type, ability or habitat.

---

# Architecture 🏛

PocketDex+ is **Protocol-Oriented MVVM** with clear layer boundaries and **Swift 6 data-race safety** enforced by the compiler.

## Key architectural benefits

- ✅ **Swift 6 language mode**: full compile-time data-race checking, with zero warnings. See [Concurrency model](#concurrency-model).
- ✅ **Protocol-Oriented**: services and stores sit behind protocols and are wired in one composition root, so dependencies can be swapped without touching call sites. View models are concrete `@Observable` classes built by `ViewModelFactory`; only `BattleView`, which runs two kinds of battle, sits behind a protocol.
- ✅ **Background data pipeline**: network JSON decodes into `Sendable` DTOs in parallel off the main thread; a `@ModelActor` turns them into SwiftData rows. `@Model` objects never cross actors.
- ✅ **Storage-First**: SwiftData is the source of truth; the network is a one-time backfill mechanism.
- ✅ **Clean Separation**: App / Features / Core / DesignSystem layers with one-way dependencies (App can see everything, Core depends on nothing).
- ✅ **Type Safety**: generics, `Sendable` snapshots crossing actor boundaries (`PokemonSearchEntry`, `Candidate`, DTOs), `@Attribute(.unique)` on every keyed cache entity (Pokemon by id, EvolutionChainEntity by chainId). Move and type data are cached as JSON files by `BattleCatalogCache`.
- ✅ **Reactive UI**: SwiftUI body re-renders driven entirely by `@Observable` view models, with views split so high-frequency updates only touch the views that read them.
- ✅ **Adaptive layout**: size-class driven, so the app adapts to wide iPhone layouts and the foldable iPhone Duo (detail on the left, grid on the right when unfolded).
- ✅ **Battle AI**: rule-based AI from [PokeBattleKit](https://github.com/brillcp/PokeBattleKit), with wild opponents met at their species' natural level.
- ✅ **Progression**: your Pokémon gain experience, level up, learn moves and evolve (PokeBattleKit's `TrainedPokemon`); wins pay prize money to spend in the shop.
- ✅ **Local Multiplayer**: host-authoritative architecture with a typed, versioned `Codable` message protocol over MultipeerConnectivity. The same `BattleViewModelProtocol` drives both AI and peer-to-peer battles with zero view changes.

### SOLID audit: 0.91 / 1.00

Scored from an audit of the app target's code (the mean of the five principles, each scored on evidence: 1.0 means essentially no violations, 0.8 minor isolated ones, 0.6 several real ones in important places):

| Principle | Score | Where it holds | Where it doesn't (yet) |
| --- | --- | --- | --- |
| **S**ingle Responsibility | 0.91 | Lobby and battle handshake are separate types; both battle modes play their entrance and turns through one `BattleEventPlayer`; the multiplayer battle view model only carries out PokeBattleKit's `PeerBattle` turn protocol; move pools come from `MovePoolBuilder` | The multiplayer lobby view model and `MultipeerService` are still fairly large |
| **O**pen/Closed | 0.88 | Every service is behind a protocol; new screens plug into `ViewModelFactory`; one `BattleView` serves both battle modes | A new message case in PokeBattleKit, or a new engine event, means editing several exhaustive `switch`es |
| **L**iskov Substitution | 0.92 | Both battle view models are interchangeable in the generic `BattleView`: they agree on `canSelectMove`, draws, and keeping the result after a disconnect; a missing catalogue or move is handled, not a crash | Only the host can re-sync its display with the engine (the guest has none) |
| **I**nterface Segregation | 0.94 | Role-based protocols, each consumer taking only its own: `PokedexImporting` / `PokedexSnapshotReading`, `MoveChoosing`, `PeerDiscovering` / `PeerMessaging`, `BattleCatalogReading` / `BattleCatalogLoading` | `chooseMove` still takes nine parameters |
| **D**ependency Inversion | 0.88 | One composition root builds every service (including the shared background store) and, through `ViewModelFactory`, every view model; environment values derive from the injected container | Battle view models build their own per-battle helpers; some view models use SwiftData's `ModelContext` directly; the multipeer transport names PokeBattleKit's message and role types |

What's left is deliberate: injecting the per-battle helpers or wrapping SwiftData would add indirection without real benefit at this size.

```
┌──────────────────────────────────────────────────────────────┐
│  App/                                                        │
│    PokedexUIApp     AppContainer (composition root)          │
│    EnvironmentValues/  (@Entry var container)                │
├──────────────────────────────────────────────────────────────┤
│  Features/                                                   │
│    Pokedex   PokemonDetail   Battle   Search                 │
│    MyTeam     Items  Multiplayer                             │
├──────────────────────────────────────────────────────────────┤
│  Core/                                                       │
│    Models/      SwiftData @Model classes                     │
│    DTOs/        Sendable Decodable network payloads          │
│    Networking/  PokeAPIClient, endpoints, JSON coders        │
│    Storage/     PokedexStore (@ModelActor)                   │
│    Services/    repository, evolution, sprites, color,       │
│                 audio, Multipeer/                            │
├──────────────────────────────────────────────────────────────┤
│  DesignSystem/                                               │
│    Components/  Colors/  Spacing  Fonts  View modifiers      │
└──────────────────────────────────────────────────────────────┘
```

## Project structure

```
PokedexUI/
├── App/
│   ├── PokedexUIApp.swift          App entry, installs the shared ModelContainer
│   ├── AppContainer.swift          Composition root (Sendable), owns every service
│   └── EnvironmentValues/          @Entry var container
├── Core/
│   ├── Models/                     @Model: Pokemon, ItemData/ItemDetail, APIItem
│   ├── DTOs/                       PokemonDTO, ItemDetailDTO, PokemonSpecies, EvolutionChain
│   ├── Networking/PokeAPI.swift    Endpoints, requests, PokeAPIClient, snake_case coders
│   ├── Storage/PokedexStore.swift  Background @ModelActor: DTO -> @Model import
│   └── Services/
│       ├── PokedexRepository       First-launch download + import, progress
│       ├── EvolutionService        Memory -> SwiftData -> network chain cache
│       ├── SpriteLoader            Concurrent image fetch + decode
│       ├── ImageColorAnalyzer      Dominant sprite color, cached per pokemon
│       ├── AudioPlayer             Pokemon cries
│       └── Multipeer/              MultipeerService, BattleMessage, PokemonSummary
├── Features/
│   ├── Pokedex/                    Root tabs, grid + routes, adaptive split layout
│   ├── PokemonDetail/              Detail screen + subviews, shared detail destination
│   ├── Items/  Search/
│   ├── Bag/                        The My bag screen
│   ├── Market/                   The Market: buying and selling, and how many
│   ├── MyTeam/                     Your Pokémon, favorites, a team member's page
│   ├── Shared/                     Used by several features: TeamMember and its row, the bag sheet,
│   │                               the wallet
│   ├── Battle/                     BattleView, view model, stage, animator, log
│   │   ├── AI/                     BattleAIService (PokeBattleKit's AI), BattleAIDriver, AIDebugLog
│   │   ├── Setup/                  Fighter picker, loadout screen
│   │   ├── Results/                After-battle rewards, conclusion and results screen
│   │   └── Subviews/
│   ├── Multiplayer/                Gym lobby, nearby trainers, handshake, peer battle view model
│   └── Starter/                    First-launch starter pick (Bulbasaur, Charmander or Squirtle)
└── DesignSystem/
    ├── Components/                 Chip, Meter, MoveCell, PokemonGrid, FloatingValuePopup, ...
    ├── Colors/                     TypeColor
    └── Spacing, Font, Color, GridLayout, SortType, Tabs, View, String+Formatting
PokedexUITests/                     Swift Testing: battle catalogue, stage, animator and view model,
                                    AI driver and debug log, rewards and results, shop, my team,
                                    nearby trainers, multiplayer handshake and battle
```

Run the tests with ⌘U. They use stand-ins for the network, audio, sprites and the player's bag, and an in-memory SwiftData store, so they need no network or simulator setup beyond the app's own.

## Concurrency model

The app target builds in the **Swift 6 language mode** with:

| Build setting | Value | What it means |
| --- | --- | --- |
| `SWIFT_VERSION` | `6.0` | Data-race safety is checked at compile time; violations are errors, not warnings |
| `SWIFT_DEFAULT_ACTOR_ISOLATION` | `nonisolated` | Code isn't main-actor unless it says so. Models and DTOs are plain `Sendable` types, no isolation annotations needed |
| `SWIFT_APPROACHABLE_CONCURRENCY` | `YES` | `nonisolated async` functions run on the caller's actor; work that must leave the main thread is an actor or marked `@concurrent` |

UI-facing types opt in to the main actor explicitly; everything else runs in the background:

| Type | Isolation | Why |
| --- | --- | --- |
| View models, `BattleAnimator`, `MoveSelection` | `@MainActor @Observable` | SwiftUI binding |
| `PokedexRepository` | `actor` | First-launch download + import pipeline |
| `PokedexStore` | `@ModelActor` | Background SwiftData `ModelContext`; created via a `@concurrent` factory so it never binds to the main thread |
| `EvolutionService` | `actor` | In-memory chain cache in front of SwiftData and the network |
| `PokeAPIClient` | `Sendable` struct, `@concurrent` fetch | JSON decodes in parallel task-group children |
| `SpriteLoader` | `Sendable` struct, `@concurrent` | Stateless, so grid cells load and decode sprites in parallel |
| `ImageColorAnalyzer` | `actor` + `@concurrent` scan | The actor only guards the cache; pixel scans run concurrently |
| `AudioPlayer`, `BattleAIService` | `actor` | AVFoundation playback, opponent picks over the whole Pokédex off the main actor |
| `MultipeerService` | `@MainActor @Observable` | MC delegate callbacks are `nonisolated` and hop to the main queue in arrival order |
| `AppContainer` | `Sendable` | Immutable references to Sendable services, so it can be the `@Entry` environment default |

**The data flow on first launch:**

```
PokeAPI ──► PokeAPIClient (@concurrent, parallel)
              │  JSON ──► Sendable DTOs (convertFromSnakeCase)
              ▼
         PokedexRepository (actor) ── throttled progress ──► PokedexViewModel (@MainActor)
              │  DTOs
              ▼
         PokedexStore (@ModelActor) ── builds @Model rows, saves
              │
              ▼  same ModelContainer
         Main ModelContext / @Query ──► SwiftUI
```

Only `Sendable` values cross actor boundaries: DTOs, counts, raw `Data` payloads, and snapshots like `PokemonSearchEntry` (search haystacks built in the background) and PokeBattleKit's `Candidate`. SwiftData `@Model` instances stay on the context that created them.

The few escape hatches are all in `MultipeerService`, because MultipeerConnectivity isn't annotated for Swift concurrency yet: a `@preconcurrency import`, one documented `@unchecked Sendable` wrapper for the invitation callback, and a `DispatchQueue.main` hop that preserves message order.

The type chart lives in PokeBattleKit as a `Sendable` value type (`TypeChart`), built from PokeAPI's types and loaded once at app launch through `BattleCatalog.load()`. `BattleEngine` is also a plain `Sendable` struct in PokeBattleKit, used on the main actor inside `BattleViewModel` but not isolated itself.

## Dependency injection

A single `AppContainer` is the composition root: every service is constructed there, behind a protocol. Views never pick services out of it; a `ViewModelFactory` builds each screen's view model with exactly the services that screen uses:

```swift
final class AppContainer: Sendable {
    let modelContainer:     ModelContainer
    let repository:         PokedexRepositoryProtocol
    let evolutionService:   EvolutionServiceProtocol
    let spriteLoader:       SpriteLoading
    let imageColorAnalyzer: ImageColorAnalyzing
    let audioPlayer:        AudioPlaying
    let battleAI:           BattleAIServiceProtocol
    let battleCatalog:      BattleCatalog          // moves + type chart for battles
    let multipeerService:   any MultipeerServicing // PeerDiscovering & PeerMessaging
    static let live = AppContainer()
}

extension EnvironmentValues {
    @Entry var container: AppContainer = .live
    var viewModels: ViewModelFactory { ViewModelFactory(container: container) }
}

@Environment(\.viewModels) private var viewModels
PokemonDetailView(viewModel: viewModels.pokemonDetail(for: pokemon))
```

The factory is split by feature (`ViewModelFactory+Pokedex`, `+Team`, `+Battle`, `+Multiplayer`); the main file holds the stores they share.

View models take only what they use: the Pokédex and Items view models take the repository, battle screens a `BattleServices` slice, the multiplayer handshake and battle only the messaging half of the multipeer service (`PeerMessaging`), and read-only code only `BattleCatalogReading`. Screens that open other screens (the fighter picker, the multiplayer handshake) get a build closure from the factory rather than constructing the next view model themselves, and the repository and evolution service share one background `PokedexStore` from an injected `PokedexStoreProvider`. A different container (with stub services, or an in-memory `ModelContainer` via `AppContainer.makeModelContainer(inMemory: true)`) can be injected the same way; the rest of the app is unaware.

## Storage

Six top-level `@Model` types, each deduped on a unique key. Nested rows (stats, abilities, sprites, etc.) live under their parent.

- `Pokemon` (id-unique): full hydrated detail, stats, sprites, moves, species fields, favorite and caught flags (`isFavorite`, `isCaught`), and what levelling needs: base experience, growth rate, the moves learned by level, merged across games (PokeBattleKit's `Learnset`), and the items a wild one can be holding, with their chances (`heldItems`)
- `ItemData` (title-keyed): item catalogue bucketed by category title (English effect texts only)
- `EvolutionChainEntity` (chainId-unique): evolution chains stored as their JSON payload
- `BagItem` (item-name-unique): one item in My bag and how many the player carries into battles
- `Wallet`: the player's money, one row
- `OwnedPokemon` (UUID-unique): a Pokémon the player owns, their starter or a catch: its species (by Pokédex id), level, experience, learned moves and the up to four it carries. Kept apart from the Pokédex rows so it survives a re-import

The Pokédex's `@Model` classes are persistence-only: they're built from DTOs by `PokedexStore` and never decoded from JSON directly. The UI reads them through the main `ModelContext` or `@Query`; after import the app only writes the favorite and caught flags on them, through `SpeciesStore`. `BagItem`, `Wallet` and `OwnedPokemon` are the player's own data, written through `BagStore` (bag and wallet) and `OwnedPokemonStore`. The Pokédex's species are read through `SpeciesStore`, and the item catalogue through `ItemStore`. Each store is used through small protocols (`BagStoring`, `WalletStoring`, `SpeciesLookup`, `FavoritesStoring`, `OwnedPokemonStoring`, `ItemCategoryReading`), so a screen gets only the part it uses. `ViewModelFactory` is the only place that builds a store; view models never touch a `ModelContext`.

Move and type effectiveness data are fetched by the app's own `PokeAPIClient` and turned into PokeBattleKit's `Move`s and `TypeChart` by `PokeAPIBattleCatalog`, which caches them as JSON files on disk via `BattleCatalogCache`. Pokemon data is immutable, so full hydration runs once and is cached forever.

---

# Adaptive layout 📱

The layout follows the horizontal size class, never the device model, so it adapts live as a window resizes or the device folds:

- **Compact width** (iPhone, folded iPhone Duo): a single navigation stack; tapping a pokemon pushes its detail with a zoom transition.
- **Regular width** (unfolded iPhone Duo, landscape on large iPhones): the detail sits in a leading column and the grid in a trailing column. `NavigationSplitView` always puts its sidebar on the leading edge, so the two columns are separate navigation stacks.

The open pokemon is carried across size-class changes, so folding or unfolding keeps it on screen.

---

# Battle System ⚔️

The battle screen is a turn-based 1v1 simulator built on top of the real PokeAPI move and type data. Both sides commit to up to 4 hand-picked moves before the fight starts, then trade turns until one side faints. Both sides start equal: no HP bonus, no handicap. The rules come from [PokeBattleKit](https://github.com/brillcp/PokeBattleKit) and follow the main games:

- **Level 50**: stats use the real formulas at level 50 with perfect IVs and no EVs, and the Gen-V+ damage formula drives every hit (STAB, uncapped type effectiveness so 4x weaknesses hit 4x, 1-in-24 crits, accuracy and damage rolls, burn penalty).
- **Turn order**: higher move priority goes first, then higher speed. Speed stat stages count (Agility doubles speed, Icy Wind slows), and paralysis halves it.
- **Move mechanics**: multi-hit moves (Bullet Seed hits 2-5 times), flinching (Fake Out works on the first turn only), recharge turns, and stat changes on the right side (Close Combat lowers its user's defences). Situational power follows the games: Low Kick by weight, Reversal by HP, Gyro Ball by Speed, Facade/Hex/Venoshock/Payback doubling when their condition holds, Foul Play and Body Press using the right stats, Seismic Toss and Super Fang as fixed damage. Moves the engine can't model faithfully, like confusion-only moves, are left out of the movepool.
- **Every Pokémon can battle**: a Pokémon that knows fewer than four usable moves fights with what it has, a form with almost no PokeAPI learnset (Mega, G-Max) uses its base species' moves, and a Pokémon with no usable attack gets Struggle.
- **Status effects**: burn and poison deal damage at the end of each turn (Toxic escalates), paralysis can skip a turn, sleep lasts 1-3 turns (Rest: 2), and a frozen Pokémon has a 20% chance each turn to thaw (Fire attacks thaw it at once).
- **Type immunities**: Electric types can't be paralyzed, Fire types can't be burned, Ice types can't be frozen, and Poison and Steel types can't be poisoned. Thunder Wave fails on Ground types, and a move with no effect (Body Slam into a Ghost type) can't inflict its status either.

At real level-50 HP, a one-on-one fight without switching would be over in a hit or two. So every Pokémon gets 4x its level-50 HP while each hit stays real-game size: a neutral same-type attack takes about a tenth of the target's HP and a super-effective one about a fifth, and a battle lasts around six turns. Healing, Rest, and burn and poison damage keep their real-game amounts.

The opponent is driven by [PokeBattleKit](https://github.com/brillcp/PokeBattleKit)'s rule-based AI. There's no language model: every decision is instant, works on every device, and is exactly what the package's whole-Pokédex simulation tests.

## What the AI does

1. **The wild opponent**
   "Battle" on a Pokémon's page meets that Pokémon in the wild, at a level rolled in its species' natural range (PokeBattleKit's `WildLevel`: from where it stands in its evolution line, its base stat total, and whether it's legendary). You send out one of your own Pokémon, at its own level, with the moves it carries.
2. **Loadout selection** (when you lock in your moves)
   The wild Pokémon carries the last four moves its species learns by its level. A species PokeAPI lists no level-up moves for gets a role-based set instead: the best attack, an attack of a different type, then a status, boost or heal move, or more coverage.
3. **Per-turn move selection**
   Every move is valued in HP of damage: attacks by the damage they'll do plus a KO bonus, boosts, statuses and heals by the damage they gain or prevent over the next few turns. It reacts to KO threats from faster opponents with priority moves. The AI only knows your moves once you've used them, as a human opponent would.

Wild Pokémon carry no items. Levels are shown on the loadout screen and the HP cards.

## After a battle

- **Win**: your Pokémon gains experience (the Gen V formula, at 2× the games' rate) and you get prize money: $20 per level of the Pokémon you beat (PokeBattleKit's `PrizeMoney`).
- **Catch**: the caught Pokémon joins you at its level, and your fighter gains the experience, without prize money.
- **Draw**: experience, no money. **Loss**: nothing.
- Level-ups teach the moves reached on the way, and an evolution is offered (never forced) on the results screen.
- **Versus**: your own Pokémon fight at level 50; the winner gets experience and prize money for the other Pokémon's own level, and a draw gives both players experience.

## HP and PP between battles

As in the games, Pokémon aren't healed after a battle: each keeps the HP it has left, its status and the PP each move has used (`OwnedPokemon.hpLost`, `statusName` and `ppUsedMoves`; kept as HP and PP used, so a level-up's extra HP lands on top), and a fainted one can't be sent out. Each use of a move spends one PP, a miss too; a move out of PP can't be picked, and once every move is out the Pokémon can only Struggle (typeless, and it costs a quarter of its HP). Heal one from its page (`HealingCenter`): lost HP, PP and statuses heal for free, and a fainted Pokémon costs $1,000 to revive, half a Revive; when every Pokémon has fainted and the money falls short, reviving is free, so there's always one to battle with. Or use an item on it there: Potions, cures and PP items (Ether, Max Ether and Leppa Berry ask which move) while it stands, a Revive, Max Revive, Revival Herb or Max Honey once it has fainted (PokeBattleKit's `useOutsideBattle(on:moveName:)`). A caught Pokémon joins as hurt as it was. Versus doesn't touch HP: both sides start full and nothing is kept.

## Money and the shop

You start with $3000, five Poké Balls and three Potions. Items usable in battle are bought in the Market, opened from My bag, the Items tab or the bag in a wild battle (what's bought there can be used in that battle), and sold back there for half: pick an item, then how many (up to 99 at a time). Besides heals, cures and balls, the Market sells the battle boosters (X items including X Accuracy, Dire Hit, Guard Spec) and PP items (Ether, Max Ether, Elixir, Max Elixir, Leppa Berry), which work as in the games. Treasures (PokeBattleKit's `Treasure`: Nuggets, Pearls, Bottle Caps, relics, lost items, fossils, Plates, Gems, Tera Shards, Apricorns, Mulch and cooking ingredients) are never sold, but the Market buys them back for half their worth. Prices come only from PokeBattleKit's own table (`BattleItem.price`, `Treasure.price(of:)`), never from PokeAPI, so the economy stays in numbers the app controls.

A win pays $20 per level of the Pokémon beaten (PokeBattleKit's `PrizeMoney`): about $100 against a first-stage wild Pokémon, $400 against a middle evolution, $700-900 against a final one.

A wild win can also drop an item, decided by PokeBattleKit's `Loot`: first an item the Pokémon was holding in the games, at PokeAPI's chance for it (`held_items`), if it's one the battle can use or a treasure; otherwise a quarter of wins (every win over a legendary or mythical) drop one item from a pool for the opponent's level, cheap heals and Poké Balls early, better heals, balls and treasures later, with treasures its types lean towards (its own Tera Shard, Gem and Plate; Pearls and Heart Scales for Water and Ice; Mushrooms for Grass, Bug and Poison; Apricorns for Grass and Bug; Stardust, Rare Bones and Nuggets for Rock, Ground and Steel; fossils for Rock). The item flies from the opponent to the player's Pokémon, goes straight into My bag and shows on the results screen. A catch, a draw and a win between two devices drop nothing. Held items are imported with the Pokédex, so an install made before drops needs reinstalling to get them.

## Heuristic strategy layer

- **`MoveScoring`**: values every move in HP of damage, using a short forecast of the fight (each side's damage per turn, who moves first, how many actions each side gets).
- **`MoveStrategy`**: the pick (weighted random among the near-best moves) and corrections (replace moves that can't work, replace support moves that would do nothing, take a guaranteed KO).
- **`LoadoutStrategy`**: role-based loadouts.

## One system for every battle

Battle quality isn't tuned battle by battle. PokeBattleKit's tests run against an offline snapshot of all of PokeAPI (every move and every Pokémon):

- **Move catalogue audit**: every PokeAPI value the engine reads must be one it knows, and every learnable move with an unusual mechanic must be explicitly modeled, approximated or excluded. A new or misread move fails a named test.
- **Whole-Pokédex simulation**: AI-vs-AI battles between random Pokémon, checking battle length, stalls, unusable picks, missed KOs and loadouts without an attack, and mirror matches (a Pokémon against its own species) checking that neither side has an edge.

## Tuning the AI

The weights live in `MoveScoring.Weights` inside PokeBattleKit. They're public static properties, so you can read (and fork) them to experiment with AI behavior:

| Weight | What it controls | Default |
| --- | --- | --- |
| `koBonus` | Bonus for a KO, scaled by its chance | 40 |
| `twoHitKOBonus` | Bonus for setting up a KO next turn | 10 |
| `futureDiscount` | Discount on value that pays off in later turns | 0.75 |
| `horizon` | Future actions boosts, statuses and heals are valued over | 2 |
| `repeatPenalty` | Mild penalty for repeating a move, to vary near-equal picks | 3 |
| `supportStreakDecay` | How fast repeated non-attacking moves lose value (prevents stall loops) | 0.5 |

After a change, run PokeBattleKit's tests to see the effect across the whole Pokédex.

---

# Local Multiplayer 🏟

Both players open the Gym tab, which advertises and browses simultaneously. Nearby trainers appear in a discovery list; tapping one sends an invite. Once both accept, each picks a Pokemon and four moves, then the battle begins. All communication is peer-to-peer over Wi-Fi or Bluetooth via MultipeerConnectivity. No servers, no accounts, no internet required.

## Authority model

**Host-authoritative.** The device that accepts the invitation becomes the host; the one that sent it becomes the guest. Only the host runs `BattleEngine`. The guest sends its move choice, receives resolved events, and renders them. This eliminates desync from random rolls (crits, accuracy, status chance).

## Message protocol

The messages and the turn protocol come from PokeBattleKit; the app adds the transport (`MultipeerService`), the lobby and the screens. A single `Codable` enum (PokeBattleKit's `BattleMessage<PokemonSummary>`) covers the full lifecycle. It's a versioned wire format (`MultipeerProtocol.version`); peers reject mismatches.

| Phase | Messages | What crosses the wire |
| --- | --- | --- |
| Handshake | `.hello`, `.challengeProposed`, `.challengeAccepted`, `.challengeDeclined` | Protocol version, `PokemonSummary` (id, name, sprites, types, stats), 4 move names |
| Battle | `.turn(.moveCommitted)`, `.turn(.itemCommitted)`, `.turn(.roundResolved)`, `.turn(.battleEnded)` | Move name + turn number, item name (and the move an Ether is for), resolved `[Event]` array, winner side |
| Session | `.rematch`, `.disconnect` | Control signals only |

Move names resolve locally via `BattleCatalog.move(named:)`. Full `Move` objects never cross the wire. Both devices share the same move database from PokeBattleKit.

## Turn synchronization

PokeBattleKit's `PeerBattle` runs the commit-collect-resolve protocol; `MultiplayerBattleViewModel` feeds it moves and messages and carries out the steps it returns:

1. Both players see the move grid
2. Player taps a move, sends `.moveCommitted(name, turnN)` to peer
3. **Host collects**: stores own move + guest's move. When both present for turn N, runs `engine.resolveRound()`, sends `.roundResolved(events, N)` to guest
4. **Guest receives**: plays the events mirrored (`Event.mirrored`), so its own pokemon is the player, and animates via `BattleAnimator`
5. Both reset for turn N+1; turn numbers make each side ignore stale or out-of-order messages

The guest reverses `.player`/`.opponent` in received events via `side.opposite` before rendering. `turnNumber` on every message prevents stale/duplicate processing.

## Key design decisions

- **Separate VM, not branching**: `MultiplayerBattleViewModel` conforms to `BattleViewModelProtocol` alongside `BattleViewModel`. `BattleView` renders either without knowing which one it has.
- **Shared components**: `TeamMemberRow`, `MoveLoadoutView`, `MovePickerGrid`, and `MoveSelection` (observable selection state class) are used by both single-player and multiplayer flows. `BattleStateReducer` handles state mutation for both battle VMs. Screen-level orchestration stays separate.
- **Rematch reuses the session**: once a battle is over, either player can ask for a rematch (`.rematch`). When both have asked, each device starts over from the opening state with the same Pokémon and moves and a fresh `PeerBattle`, so turn numbers start over on both sides.

---

# Battle UX flow 🎮

### Single-player (AI)

```
Detail view
   │ (tap Battle: challenge this Pokémon)
   ▼
Fighter picker sheet  <-- your Pokémon, with level, HP and XP
   │ (tap your fighter)
   ▼
Loadout screen
   │ - Hydrate both pokemon (cache or network)
   │ - Wild level picked in the species' range
   │ - Opponent carries the last 4 moves its species learns by that level
   │ - Player's carried 4 selected, learned moves ranked for the matchup
   │ (tap Battle)
   ▼
Battle view
   - Arena renders frame 1 (state built in init)
   - Each turn: player taps move ->
       AI picks opponent's move ->
       Engine resolves both in speed order ->
       Events animate (lunge, shake, damage, faint)
   │ (won, caught or drawn)
   ▼
Results
   - XP bar, level-ups, new moves, evolution offer
```

The battle screen never holds the loadout sheet open: every preflight task either completes before the player commits, or runs lazily inside the battle view itself. The move grid is disabled while the AI resolves the opponent's pick so the player can't double-tap into a stale turn.

### Multiplayer (Gym)

```
Gym tab
   │ (advertise + browse simultaneously)
   ▼
Discovery list
   │ (tap a nearby trainer)
   ▼
Invitation alert on peer device
   │ (accept)
   ▼
Pick your fighter (your Pokémon, at Lv.50)
   │ (tap a pokemon)
   ▼
Pick moves (MoveLoadoutView)
   │ - Player picks 4 moves
   │ - Sends ChallengePayload to peer
   │ - "Waiting for opponent..." until peer submits
   │ (both ready)
   ▼
Battle view
   - Same BattleView, driven by MultiplayerBattleViewModel
   - Moves committed over MC, host resolves, guest renders events
```

---

# Data loading 📥

The first launch downloads everything once; every later launch reads from SwiftData with zero network calls.

| Worker | What it pulls | When |
| --- | --- | --- |
| `PokeBattleKit` | Type chart (18 type damage relations) + full move catalogue | App launch via `BattleCatalog.load()` (retried by the loadout screen if it failed) |
| `PokedexRepository` | `/pokemon?limit=1150` index, then every detail + species in parallel | First launch, with a progress overlay |
| `EvolutionService` | Every evolution chain referenced by the species | First launch (prefetch), then cache-first on detail screens |
| `PokedexRepository` | Full item catalogue, grouped by category | At launch, alongside the battle catalogue (My bag shows the items' pictures), or on the first Items tab visit if that comes first; both share one import |

Decoding happens in parallel off the main thread, the import runs on the background `PokedexStore`, and the main thread only receives whole-percent progress updates. Sprites are fetched, decoded, and color-analyzed concurrently as grid cells appear; dominant colors are cached in-process by pokemon id.

---

# Design System 🎨

Pixel font, gameboy-style aesthetic, glass effects:

- **`DesignKit.Spacing.Primitive`**: the spacing scale (`s0`, `s2`, `s4`, `s6`, `s8`, `s12`, `s16`, then 8-point steps up to `s56`). Every padding and stack spacing in the app uses it instead of literal numbers.
- **`Chip`**: small inline pill used for type tags, generation badges, status pills, effectiveness markers. Always a 2-point corner radius (capsules look too modern next to the pixel font).
- **`MoveCell`**: shared between the battle move grid and the loadout move picker, switched via a `Mode` enum.
- **`TypeColor`**: centralized type-to-color map used by every move chip, type tag, and weakness grid row.
- **`PokemonGrid<Cell>`**: generic grid taking a `GridLayout` and a `@ViewBuilder` cell closure. Handles only scrolling and layout; navigation, search, and overlays are the caller's responsibility.
- **`PokedexGridView`**: wraps `PokemonGrid` with color-analyzed cells (dominant-color backgrounds via `ImageColorAnalyzer`), a loading overlay, and either `NavigationLink` routing (compact width) or selection (side-by-side layout). Toggleable between 3 and 4 columns.
- **`PokemonSpriteCard`**: sprite-over-name grid cell with type chips. Used by search results, favorites and type lists.
- **`PokemonPickerGrid`**: `PokemonGrid` of sprite cards with a selection callback. Used by favorites.
- **`Meter`**: the HP and XP bar, with its label.
- **`FloatingValuePopup`** / **`FloatingPopupStack`**: the rising "+1" and damage labels, stacked so quick taps each get their own.

The bag sheet and the money (`BagSheet`, `WalletBadge`, `MoneyBadge`) live in `Features/Shared`, used by Items, My bag, My team, the Market and battles. Views read the money through `@WalletMoney`.
- **`GridLayout`**: single source of truth for grid column counts and spacing across the app (`.two`, `.three`, `.four`).
- **`MoveLoadoutView`**: caller-provided header + `MovePickerGrid` + caller-provided bottom bar. The one move screen for single-player and multiplayer.
- **`MovePickerGrid`**: 2-column move grid with toggle selection and optional type effectiveness annotations.
- **`pixelPercent()` / `pixelFontSafe`**: formatting helpers that avoid the non-breaking spaces format styles insert, which the pixel font would draw as underscores.

---

# Modernized with Apple's Xcode agent skills 🧠

The codebase has been reviewed and modernized with the **agent skills Apple ships for Xcode's coding assistant**. These are Apple-written guides that an agent loads before reviewing or writing code. Export them to disk with:

```sh
xcrun agent skills export --output-dir xcode-skills
```

Each skill is a folder with a `SKILL.md` and a `references/` directory. The ones applied here:

| Skill | Applied to |
| --- | --- |
| `swiftui-specialist` | Data flow and `@Observable` granularity, environment values (`@Entry`), view structure, `ForEach` identity, conditional modifiers, soft-deprecated APIs, animations (`@Animatable`) |
| `swiftui-whats-new-27` | SDK 27 changes (`@State` macro, `@ContentBuilder`, toolbar, `AsyncImage`, swipe and reorder APIs) |
| `app-resizability` | Size-class driven layout instead of device or idiom checks, ready for resizable windows and the foldable iPhone Duo |

On top of that, the project moved to the Swift 6 language mode with the concurrency setup described in [Concurrency model](#concurrency-model).

---

# Dependencies 🔗

| Package | What it does |
| --- | --- |
| [Networking](https://github.com/brillcp/Networking) | Thin actor-based `URLSession` wrapper with a generic `Requestable` protocol driving every PokeAPI endpoint |
| [PokeBattleKit](https://github.com/brillcp/PokeBattleKit) | Standalone battle engine: damage calculator, type chart, move/combatant models, and heuristic AI strategies (scoring, picking, adjustments) |

```swift
dependencies: [
    .package(url: "https://github.com/brillcp/Networking.git", .upToNextMajor(from: "0.10.1")),
    .package(url: "https://github.com/brillcp/PokeBattleKit.git", .upToNextMajor(from: "0.2.1"))
]
```

---

# Getting started 🚀

1. Clone the repo and open `PokedexUI.xcodeproj`.
2. Select the `PokedexUI` target and pick your own team under **Signing & Capabilities**.
3. Run on an iPhone or the simulator. The first launch downloads the Pokédex from PokeAPI (it needs a connection; a Retry button appears if it fails), and every later launch reads from SwiftData.

Multiplayer needs two devices on the same network; the Gym tab asks for Local Network permission the first time.

---

# Localization 🌍

All user-facing text lives in `Localizable.strings` with dotted keys grouped by screen (`"myBag.title" = "My bag";`), and plurals in `Localizable.stringsdict`. Views and the app's components take `LocalizedStringKey`s, so they pass keys straight in (`Text("myBag.title")`, `Chip("detail.legendary")`), with interpolated values for formatted strings (`Text("move.pp \(pp)")` looks up `"move.pp %lld"`). A `String` value (a name from the data) is shown as is. Code that needs a `String` (view models, the battle log) uses `Localized("key", args…)`. Battle log lines are whole-sentence keys with placeholders (`"%1$@ used %2$@"`), filled with styled parts by `LocalizedAttributed`, so a translation can reorder the words and keep the colors. English is the only language so far.

---

# Requirements ❗️

- Xcode 27 (iOS 27 SDK)
- iOS 26+ (for Liquid Glass, `@Observable`, SwiftData)
- Swift 6 language mode (default actor isolation `nonisolated`, Approachable Concurrency)
- Local Network permission for multiplayer (prompted automatically on first Gym use)
