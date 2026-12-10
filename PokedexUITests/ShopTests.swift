import SwiftData
import Testing
@testable import PokedexUI

@MainActor
@Suite("Shop")
struct ShopTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    @Test("Sells only battle items with a price")
    func sellsBattleItems() {
        let shop = shop()
        #expect(shop.price(of: "potion") == 300)
        #expect(shop.price(of: "bicycle") == nil, "Not usable in battle")
        #expect(shop.price(of: "master-ball") == nil, "No price")
    }

    @Test("Buying takes the price and adds one to the bag")
    func buy() {
        bag.earn(500)
        let shop = shop()

        #expect(shop.buy("potion"))
        #expect(bag.money == 200)
        #expect(bag.count(of: "potion") == 1)
    }

    @Test("Can't buy without the money")
    func tooPoor() {
        bag.earn(299)
        let shop = shop()

        #expect(!shop.canAfford("potion"))
        #expect(!shop.buy("potion"))
        #expect(bag.money == 299)
        #expect(bag.count(of: "potion") == 0)
    }

    @Test("Selling takes one from the bag for half the price")
    func sell() {
        bag.add("potion", count: 2)
        let shop = shop()

        #expect(shop.sellingPrice(of: "potion") == 150)
        #expect(shop.sell("potion"))
        #expect(bag.money == 150)
        #expect(bag.count(of: "potion") == 1)
    }

    @Test("Can't sell what isn't in the bag")
    func sellNothing() {
        #expect(!shop().sell("potion"))
        #expect(bag.money == 0)
    }

    @Test("Can't spend more than the wallet holds")
    func overspend() {
        bag.earn(100)
        #expect(!bag.spend(101))
        #expect(bag.spend(100))
        #expect(bag.money == 0)
    }
}

// MARK: - Private functions

private extension ShopTests {
    var bag: BagStore { BagStore(modelContext: container.mainContext) }

    func shop() -> Shop {
        Shop(bag: bag, wallet: bag, prices: FixedPrices())
    }
}

/// Potions and bicycles at their PokeAPI prices; Master Balls unpriced.
private struct FixedPrices: ItemPricing {
    func price(of itemName: String) -> Int? {
        ["potion": 300, "bicycle": 1000000][itemName]
    }
}
