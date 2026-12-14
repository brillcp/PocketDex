import Foundation
import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Market")
struct MarketViewModelTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    @Test("Buy lists every item the shop sells, in PokeBattleKit's order")
    func stock() {
        let market = market()
        let sold = BattleItem.all.map(\.name).filter { BattleItem.price(of: $0) != nil }
        #expect(market.itemNames == sold)
        #expect(market.itemNames.first == "potion")
        #expect(!market.itemNames.contains("master-ball"))
    }

    @Test("Buying asks how many, then takes the total and fills the bag")
    func buy() {
        bag.earn(1000)
        let market = market()

        market.choose("potion")
        #expect(market.chosen == "potion")
        #expect(market.maxQuantity(of: "potion") == 5, "$1000 at $200")
        market.quantity = 3
        #expect(market.total == 600)
        #expect(market.confirm())

        #expect(market.chosen == nil)
        #expect(market.tradeCount == 1)
        #expect(bag.money == 400)
        #expect(bag.count(of: "potion") == 3)
        #expect(market.money == 400)
        #expect(market.count(of: "potion") == 3)
    }

    @Test("Can't buy more than the money covers, or more than 99")
    func buyLimits() {
        bag.earn(500)
        let market = market()
        market.choose("potion")
        market.quantity = 3
        #expect(!market.canConfirm)
        #expect(!market.confirm())
        #expect(bag.money == 500)

        bag.earn(1_000_000)
        market.refresh()
        #expect(market.maxQuantity(of: "potion") == MarketViewModel.maxQuantity)
    }

    @Test("An item the money can't cover can't be chosen")
    func tooPoor() {
        bag.earn(100)
        let market = market()
        #expect(!market.isAvailable("potion"))
        market.choose("potion")
        #expect(market.chosen == nil)
    }

    @Test("Sell lists what the bag holds and pays half the price for each")
    func sell() {
        bag.add("potion", count: 3)
        bag.add("poke-ball", count: 1)
        let market = market()
        market.mode = .sell

        #expect(market.itemNames == ["potion", "poke-ball"])
        #expect(market.price(of: "potion") == 100)
        market.choose("potion")
        #expect(market.maxQuantity(of: "potion") == 3)
        market.quantity = 2
        #expect(market.confirm())

        #expect(bag.money == 200)
        #expect(bag.count(of: "potion") == 1)

        market.choose("potion")
        #expect(market.confirm())
        #expect(market.itemNames == ["poke-ball"], "The last one sold leaves the list")
    }

    @Test("Sell lists treasures after the items, and Buy never does")
    func sellTreasures() {
        bag.add("potion", count: 1)
        bag.add("pearl", count: 1)
        let market = market()
        #expect(!market.itemNames.contains("pearl"))

        market.mode = .sell
        #expect(market.itemNames == ["potion", "pearl"])
        #expect(market.price(of: "pearl") == 1_000)
        market.choose("pearl")
        #expect(market.confirm())
        #expect(bag.money == 1_000)
    }

    @Test("Cancelling leaves the money and the bag as they were")
    func cancel() {
        bag.earn(1000)
        let market = market()
        market.choose("potion")
        market.cancel()

        #expect(market.chosen == nil)
        #expect(!market.confirm())
        #expect(bag.money == 1000)
    }
}

// MARK: - Private functions

private extension MarketViewModelTests {
    var bag: BagStore { BagStore(modelContext: container.mainContext) }

    func market() -> MarketViewModel {
        MarketViewModel(shop: Shop(bag: bag, wallet: bag))
    }
}
