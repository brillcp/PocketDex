import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("My team")
struct MyTeamTests {
    let container = AppContainer.makeModelContainer(inMemory: true)
    let learnset = Learnset([
        .init(move: "scratch", level: 1), .init(move: "growl", level: 1), .init(move: "ember", level: 4),
    ])
    let catalog = StubCatalog(allMoves: [Fixtures.move("scratch"), Fixtures.move("growl"), Fixtures.move("ember", type: "fire")])

    @Test("A species can be starred and unstarred, separate from owning one")
    func favorites() {
        let store = store
        let mewtwo = Fixtures.pokemon(id: 150, name: "mewtwo", in: container.mainContext)

        #expect(species.toggleFavorite(150))
        #expect(mewtwo.isFavorite)
        #expect(store.ownedPokemon().isEmpty, "Starring doesn't own it")
        #expect(!species.toggleFavorite(150))
        #expect(!species.isFavorite(150))
    }

    @Test("A team member is built at its own level, with the moves it carries")
    func member() throws {
        let owned = store.addPokemon(charmander(), level: 5)
        let member = try #require(members.member(owned))

        #expect(member.combatant.level == 5)
        #expect(member.moves.map(\.name) == owned.carriedMoves)
        #expect(member.species.id == 4)
    }

    @Test("Opening a team member selects the moves it carries, and a change is saved")
    func carriedMoves() async throws {
        let owned = store.addPokemon(charmander(), level: 5)
        let viewModel = TeamMemberViewModel(
            member: try #require(members.member(owned)),
            store: store,
            bag: BagStore(modelContext: container.mainContext),
            healingCenter: HealingCenter(store: store, wallet: BagStore(modelContext: container.mainContext), members: members),
            catalog: catalog,
            movePools: MovePoolBuilder(catalog: catalog, baseForms: NoBaseForms())
        )

        await viewModel.prepare()
        #expect(viewModel.selection.selectedNames == Set(owned.carriedMoves))

        let ember = try #require(catalog.move(named: "ember"))
        viewModel.selection.toggle(ember)
        viewModel.carrySelection()

        #expect(Set(owned.carriedMoves) == ["scratch", "growl"])
    }

    @Test("Releasing a team member, once confirmed, lets it go; its species stays caught")
    func release() throws {
        let charmander = charmander()
        let kept = store.addPokemon(charmander, level: 5)
        let extra = store.addPokemon(charmander, level: 3)
        let viewModel = teamViewModel()
        viewModel.update(owned: store.ownedPokemon())
        let member = try #require(viewModel.team.first { $0.owned.id == extra.id })

        viewModel.askToRelease(member)
        #expect(viewModel.releasing?.id == member.id, "Waits for the player")
        #expect(store.ownedPokemon().count == 2)

        viewModel.release(member)
        #expect(viewModel.releasing == nil)
        #expect(store.ownedPokemon().map(\.id) == [kept.id])
        #expect(charmander.isCaught)
    }

    @Test("A team member keeps its HP and status, and shows them")
    func condition() throws {
        let owned = store.addPokemon(charmander(), level: 5)
        owned.hpLost = 5
        owned.statusName = Status.burn.rawValue
        let member = try #require(members.member(owned))

        #expect(member.combatant.currentHP == member.combatant.maxHP - 5)
        #expect(member.combatant.status == .burn)
        #expect(!member.isFainted)
    }

    @Test("A Potion from the bag heals it, and a Revive brings it back once fainted; each is used up")
    func useItems() throws {
        let bag = BagStore(modelContext: container.mainContext)
        bag.add("potion", count: 1)
        bag.add("revive", count: 1)
        let owned = store.addPokemon(charmander(), level: 5)
        owned.hpLost = 5
        let viewModel = memberViewModel(for: owned, bag: bag)

        #expect(viewModel.hasUsableItems)
        #expect(!viewModel.canUse(try #require(BattleItem.named("revive"))), "Not fainted")
        viewModel.use(try #require(BattleItem.named("potion")))
        #expect(owned.hpLost == 0)
        #expect(viewModel.member.combatant.currentHP == viewModel.member.combatant.maxHP)
        #expect(bag.count(of: "potion") == 0)

        owned.hpLost = 999
        let fainted = memberViewModel(for: owned, bag: bag)
        #expect(fainted.member.isFainted)
        fainted.use(try #require(BattleItem.named("revive")))
        #expect(!fainted.member.isFainted)
        #expect(fainted.member.combatant.currentHP == fainted.member.combatant.maxHP / 2)
        #expect(bag.count(of: "revive") == 0)
    }

    @Test("One Pokemon heals on its own page: free while it stands, the fee once it has fainted")
    func healOne() throws {
        let charmander = charmander()
        let hurt = store.addPokemon(charmander, level: 5)
        hurt.hpLost = 5
        hurt.statusName = Status.burn.rawValue
        let fainted = store.addPokemon(charmander, level: 5)
        fainted.hpLost = 999
        bag.earn(1_500)

        let hurtPage = memberViewModel(for: hurt, bag: bag)
        #expect(hurtPage.needsHealing)
        #expect(hurtPage.healingCost == 0)
        hurtPage.heal()
        #expect(!hurtPage.needsHealing)
        #expect(hurt.hpLost == 0 && hurt.status == .none)
        #expect(bag.money == 1_500)

        let faintedPage = memberViewModel(for: fainted, bag: bag)
        #expect(faintedPage.healingCost == HealingCenter.revivalFee)
        faintedPage.heal()
        #expect(!faintedPage.member.isFainted)
        #expect(bag.money == 500)
    }

    @Test("While another Pokemon can battle, a fainted one can't be healed without the fee")
    func healOneTooPoor() {
        let charmander = charmander()
        store.addPokemon(charmander, level: 5)
        let fainted = store.addPokemon(charmander, level: 5)
        fainted.hpLost = 999
        bag.earn(999)
        let page = memberViewModel(for: fainted, bag: bag)

        #expect(!page.canHeal)
        page.heal()
        #expect(page.member.isFainted)
        #expect(fainted.hpLost == 999)
        #expect(bag.money == 999)
    }

    @Test("With every Pokemon fainted and too little money, reviving one is free")
    func healOneStranded() {
        let charmander = charmander()
        let first = store.addPokemon(charmander, level: 5)
        first.hpLost = 999
        let second = store.addPokemon(charmander, level: 5)
        second.hpLost = 999
        bag.earn(500)

        let firstPage = memberViewModel(for: first, bag: bag)
        #expect(firstPage.healingCost == 0)
        #expect(firstPage.canHeal)
        firstPage.heal()
        #expect(!firstPage.member.isFainted)
        #expect(bag.money == 500)

        let secondPage = memberViewModel(for: second, bag: bag)
        #expect(secondPage.healingCost == HealingCenter.revivalFee, "One can battle again, so the next costs the fee")
        #expect(!secondPage.canHeal)
    }

    @Test("The last team member can't be released")
    func keepsLast() throws {
        store.addPokemon(charmander(), level: 5)
        let viewModel = teamViewModel()
        viewModel.update(owned: store.ownedPokemon())
        let member = try #require(viewModel.team.first)

        #expect(!viewModel.canRelease)
        viewModel.askToRelease(member)
        viewModel.release(member)
        #expect(viewModel.releasing == nil)
        #expect(store.ownedPokemon().count == 1)
    }
}

// MARK: - Private functions

private extension MyTeamTests {
    func memberViewModel(for owned: OwnedPokemon, bag: BagStore) -> TeamMemberViewModel {
        TeamMemberViewModel(
            member: members.member(owned)!,
            store: store,
            bag: bag,
            healingCenter: HealingCenter(store: store, wallet: bag, members: members),
            catalog: catalog,
            movePools: MovePoolBuilder(catalog: catalog, baseForms: NoBaseForms())
        )
    }

    func teamViewModel() -> MyTeamViewModel {
        MyTeamViewModel(members: members, store: store) { member in
            TeamMemberViewModel(
                member: member,
                store: store,
                bag: BagStore(modelContext: container.mainContext),
                healingCenter: HealingCenter(store: store, wallet: BagStore(modelContext: container.mainContext), members: members),
                catalog: catalog,
                movePools: MovePoolBuilder(catalog: catalog, baseForms: NoBaseForms())
            )
        }
    }

    var store: OwnedPokemonStore { OwnedPokemonStore(modelContext: container.mainContext) }
    var bag: BagStore { BagStore(modelContext: container.mainContext) }
    var species: SpeciesStore { SpeciesStore(modelContext: container.mainContext) }
    var members: TeamMembers { TeamMembers(species: species, catalog: catalog, rules: .standard) }

    func charmander() -> Pokemon {
        Fixtures.pokemon(id: 4, name: "charmander", growthRateName: "medium-slow", learnset: learnset, in: container.mainContext)
    }
}
