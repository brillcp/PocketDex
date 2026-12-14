import Foundation
import SwiftData
import Testing
import PokeBattleKit
@testable import PokedexUI

@MainActor
@Suite("Shop")
struct ShopTests {
    let container = AppContainer.makeModelContainer(inMemory: true)

    @Test("Sells only battle items a shop sells, at PokeBattleKit's price")
    func sellsBattleItems() {
        let shop = shop()
        #expect(shop.price(of: "potion") == 200)
        #expect(shop.price(of: "super-potion") == BattleItem.price(of: "super-potion"))
        #expect(shop.price(of: "bicycle") == nil, "Not usable in battle")
        #expect(shop.price(of: "master-ball") == nil, "No shop sells it")
    }

    @Test("Buying takes the price and adds one to the bag")
    func buy() {
        bag.earn(500)
        let shop = shop()

        #expect(shop.buy("potion"))
        #expect(bag.money == 300)
        #expect(bag.count(of: "potion") == 1)
    }

    @Test("Can't buy without the money")
    func tooPoor() {
        bag.earn(199)
        let shop = shop()

        #expect(!shop.canAfford("potion"))
        #expect(!shop.buy("potion"))
        #expect(bag.money == 199)
        #expect(bag.count(of: "potion") == 0)
    }

    @Test("Selling takes one from the bag for half the price")
    func sell() {
        bag.add("potion", count: 2)
        let shop = shop()

        #expect(shop.sellingPrice(of: "potion") == 100)
        #expect(shop.sell("potion"))
        #expect(bag.money == 100)
        #expect(bag.count(of: "potion") == 1)
    }

    @Test("Buying several takes the price of each and adds them all")
    func buySeveral() {
        bag.earn(700)
        let shop = shop()

        #expect(shop.canAfford("potion", count: 3))
        #expect(!shop.canAfford("potion", count: 4))
        #expect(shop.buy("potion", count: 3))
        #expect(bag.money == 100)
        #expect(bag.count(of: "potion") == 3)
        #expect(!shop.buy("potion", count: 1), "$100 left")
    }

    @Test("Selling several pays half the price for each, but not more than the bag holds")
    func sellSeveral() {
        bag.add("potion", count: 3)
        let shop = shop()

        #expect(!shop.sell("potion", count: 4))
        #expect(bag.count(of: "potion") == 3)
        #expect(shop.sell("potion", count: 2))
        #expect(bag.money == 200)
        #expect(bag.count(of: "potion") == 1)
    }

    @Test("Treasures are bought back for half their worth, but never sold")
    func treasures() {
        bag.add("nugget", count: 2)
        let shop = shop()

        #expect(shop.price(of: "nugget") == nil, "Not for sale")
        #expect(shop.sellingPrice(of: "nugget") == 5_000)
        #expect(shop.sell("nugget", count: 2))
        #expect(bag.money == 10_000)
        #expect(bag.count(of: "nugget") == 0)
    }

    @Test("Can't sell what isn't in the bag")
    func sellNothing() {
        #expect(!shop().sell("potion"))
        #expect(bag.money == 0)
    }

    @Test("PokeAPI's price for an item doesn't change the shop's")
    func ownPrices() async throws {
        let dto = try JSONDecoder.pokeAPI().decode(ItemDetailDTO.self, from: Data(Self.potion.utf8))
        let store = await PokedexStore.make(modelContainer: container)
        try await store.importItems([dto])

        #expect(shop().price(of: "potion") == 200, "Not PokeAPI's 300")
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
        Shop(bag: bag, wallet: bag)
    }

    /// A trimmed `/item/potion`, with made-up prices in three games.
    static let potion = """
    {"id":17,"name":"potion","sprites":{"default":"https://example.com/potion.png"},
     "prices":[
      {"purchase_price":200,"sell_price":100,"version_group":{"name":"sword-shield","url":""}},
      {"purchase_price":300,"sell_price":150,"version_group":{"name":"scarlet-violet","url":""}},
      {"purchase_price":250,"sell_price":125,"version_group":{"name":"legends-za","url":""}}],
     "category":{"name":"healing","url":""},
     "effect_entries":[{"short_effect":"Restores 20 HP.","language":{"name":"en","url":""}}]}
    """
}

