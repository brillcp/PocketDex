import SwiftUI

/// The Market, as in the games: buy any item the shop sells, or sell
/// back what's in "My bag" for half its price. Tapping an item asks how
/// many (`MarketQuantitySheet`). A sheet, opened from "My bag" and from
/// the Items tab.
struct MarketView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State var viewModel: MarketViewModel

    var body: some View {
        ScrollView {
            LazyVGrid(columns: GridLayout.three.layout, spacing: GridLayout.three.spacing) {
                ForEach(viewModel.itemNames, id: \.self, content: cell)
            }
            .animation(DesignKit.Animation.Primitive.easeInOut25, value: viewModel.itemNames)
            .safeAreaBar(edge: .top) {
                Picker("market.mode", selection: $viewModel.mode) {
                    Text("market.buy").tag(MarketViewModel.Mode.buy)
                    Text("market.sell").tag(MarketViewModel.Mode.sell)
                }
                .pickerStyle(.segmented)
                .environment(\.colorScheme, .dark)
                .padding()
            }
        }
        .font(.pixel14)
        .foregroundStyle(.white)
        .scrollIndicators(.hidden)
        .background {
            if viewModel.mode == .sell, viewModel.itemNames.isEmpty {
                Text("market.nothingToSell")
                    .foregroundStyle(.secondary)
                    .font(.pixel14)
            }
        }
        .applyPokedexStyling(title: Market.title, navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
        .toolbar {
            WalletToolbarItem()
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .cancel, action: close)
            }
        }
        .onAppear(perform: viewModel.refresh)
        .sheet(isPresented: showsQuantity) {
            if let chosen = viewModel.chosen {
                MarketQuantitySheet(viewModel: viewModel, itemName: chosen)
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.tradeCount)
    }
}

// MARK: - Private
private extension MarketView {
    func close() {
        dismiss()
    }

    /// Up while an item is chosen; swiping it away cancels.
    var showsQuantity: Binding<Bool> {
        Binding {
            viewModel.chosen != nil
        } set: { isShown in
            if !isShown { viewModel.cancel() }
        }
    }

    /// The item with its price, and for selling how many the bag holds.
    /// Dimmed when none can be traded: money short, or none to sell.
    func cell(for itemName: String) -> some View {
        let isAvailable = viewModel.isAvailable(itemName)
        return Button {
            viewModel.choose(itemName)
        } label: {
            BagItemCard(itemName: itemName) {
                VStack(spacing: DesignKit.Spacing.Primitive.s4) {
                    Text("money.amount \(viewModel.price(of: itemName).pixelFormatted)")
                        .foregroundStyle(.yellow)
                    if viewModel.mode == .sell {
                        Text("battle.bag.count \(viewModel.count(of: itemName))")
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText(value: Double(viewModel.count(of: itemName))))
                    }
                }
                .font(.pixel12)
                .monospacedDigit()
            }
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : Opacity.disabled)
        .transition(.blurReplace)
    }
}
