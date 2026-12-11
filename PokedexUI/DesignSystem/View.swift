import SwiftUI

extension View {
    /// Shared navigation-bar look: the title in the pixel font in the bar's
    /// top-left corner, an opaque tinted bar, and a full-bleed background.
    /// Pass `background: nil` for screens that draw their own (e.g. the
    /// detail view's mesh gradient).
    ///
    /// The title stays in the corner when the content scrolls. It's still
    /// the screen's navigation title, hidden from the bar, so the next
    /// screen's back button shows it. When a camera sits where the bar's
    /// buttons are, as on a folded iPhone Duo, the bar uses its standard
    /// title instead, so its buttons move clear of the camera.
    ///
    /// Like `Text`, a string literal title is a localization key, and a
    /// `String` value (a name from the data) is shown as is.
    func applyPokedexStyling(
        title: LocalizedStringKey,
        navColor: Color,
        titleColor: Color = .white,
        background: Color? = Color.darkGrey
    ) -> some View {
        modifier(PokedexNavigationBar(title: Text(title), navColor: navColor, titleColor: titleColor, background: background))
    }

    @_disfavoredOverload
    func applyPokedexStyling<S: StringProtocol>(
        title: S,
        navColor: Color = Color.pokedexRed,
        titleColor: Color = .white,
        background: Color? = Color.darkGrey
    ) -> some View {
        modifier(PokedexNavigationBar(title: Text(title), navColor: navColor, titleColor: titleColor, background: background))
    }
}

/// The modifier behind `applyPokedexStyling`, after the leading title in
/// Munin: the title in the bar's top-left corner, or the bar's standard
/// title when a camera is in the way.
private struct PokedexNavigationBar: ViewModifier {
    /// The bar uses its standard title instead of the corner one, because
    /// a camera sits where the bar's buttons are.
    @State private var usesStandardTitle = false

    /// Also the navigation title, for the next screen's back button.
    let title: Text
    let navColor: Color
    let titleColor: Color
    let background: Color?

    /// The widest the corner title gets before it truncates, so a long one
    /// stays on one line instead of moving into the bar's overflow menu.
    static let maximumTitleWidth: CGFloat = 250

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .toolbarTitleDisplayMode(usesStandardTitle ? .inlineLarge : .inline)
            .toolbar(removing: usesStandardTitle ? nil : .title)
            .toolbar {
                if !usesStandardTitle {
                    ToolbarItem(placement: .topBarLeading) {
                        MaximumWidth(Self.maximumTitleWidth) {
                            title
                                .font(.pixel18)
                                .foregroundStyle(titleColor)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .toolbarBackground(navColor, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .background { background?.ignoresSafeArea() }
            .background {
                Color.clear
                    .ignoresSafeArea()
                    .onGeometryChange(for: Bool.self, of: hasCameraInBar) { usesStandardTitle = $0 }
            }
    }
}

/// Returns whether a camera sits in the top trailing corner, where the
/// bar's buttons are, as on a folded iPhone Duo.
///
/// The proxy covers the whole screen, including the bar. A camera in the
/// middle of the top edge, like the Dynamic Island, doesn't count.
///
/// A free function rather than a member of the modifier, so it can be
/// passed to `onGeometryChange` as a `@Sendable` function.
nonisolated private func hasCameraInBar(_ proxy: GeometryProxy) -> Bool {
    guard #available(iOS 27.1, *) else { return false }
    let size = proxy.size
    return proxy.reservedRegions(kind: .occlusion).contains { region in
        region.frame.midX > size.width * 0.6 && region.frame.midY < size.height * 0.2
    }
}

/// Sizes its content to its natural width, but no wider than `maximum`,
/// where its text truncates. A toolbar item isn't offered a width, so
/// without this a long title takes its full width.
private struct MaximumWidth: Layout {
    let maximum: CGFloat

    init(_ maximum: CGFloat) {
        self.maximum = maximum
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        return subview.sizeThatFits(cappedProposal(for: subview, height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        subview.place(at: bounds.origin, proposal: cappedProposal(for: subview, height: proposal.height))
    }

    /// The content's natural width, capped at `maximum`.
    private func cappedProposal(for subview: LayoutSubview, height: CGFloat?) -> ProposedViewSize {
        let natural = subview.sizeThatFits(.unspecified).width
        return ProposedViewSize(width: min(natural, maximum), height: height)
    }
}
