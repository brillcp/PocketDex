import SwiftUI

/// How many of an item to buy or sell in the Market, with how many the
/// bag holds and the total, and the button that makes the trade.
struct MarketQuantitySheet: View {
    @State private var height: CGFloat = 0

    @Bindable var viewModel: MarketViewModel
    let itemName: String

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s24) {
            HStack(spacing: DesignKit.Spacing.Primitive.s16) {
                ItemImage(itemName: itemName)
                    .frame(width: DesignKit.Spacing.Primitive.s48, height: DesignKit.Spacing.Primitive.s48)
                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
                    Text(itemName.pretty)
                        .font(.pixel14)
                    Text("market.inBag \(viewModel.count(of: itemName))")
                        .font(.pixel12)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText(value: Double(viewModel.count(of: itemName))))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                QuantityStepper(value: $viewModel.quantity, range: 1...max(1, viewModel.maxQuantity(of: itemName)))
                Spacer()
                MoneyBadge(money: viewModel.total)
            }

            PrimaryCapsuleButton(
                icon: viewModel.mode == .buy ? MyBag.icon : "dollarsign",
                title: viewModel.mode == .buy ? "market.buy" : "market.sell",
                isEnabled: viewModel.canConfirm,
                action: confirm
            )
        }
        .padding(DesignKit.Spacing.Primitive.s24)
        .foregroundStyle(.white)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            height = newHeight
        }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.darkGrey)
    }
}

// MARK: - Private
private extension MarketQuantitySheet {
    func confirm() {
        viewModel.confirm()
    }
}

/// Round minus and plus around a count, kept within `range`; the count
/// rolls to its new value.
private struct QuantityStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s16) {
            Button(action: decrease) {
                roundIcon(DesignKit.Icon.decrease)
            }
            .disabled(value <= range.lowerBound)
            .opacity(value > range.lowerBound ? 1 : Opacity.disabled)

            Text("battle.bag.count \(value)")
                .font(.pixel14)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .contentTransition(.numericText(value: Double(value)))
                .animation(DesignKit.Animation.Primitive.easeInOut20, value: value)

            Button(action: increase) {
                roundIcon(DesignKit.Icon.increase)
            }
            .disabled(value >= range.upperBound)
            .opacity(value < range.upperBound ? 1 : Opacity.disabled)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(trigger: value) { old, new in
            new > old ? .increase : .decrease
        }
    }

    private func roundIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .bold))
            .frame(width: DesignKit.Spacing.Primitive.s32, height: DesignKit.Spacing.Primitive.s32)
            .background(.quinary, in: .circle)
            .contentShape(.circle)
    }

    private func decrease() {
        value = max(range.lowerBound, value - 1)
    }

    private func increase() {
        value = min(range.upperBound, value + 1)
    }
}
