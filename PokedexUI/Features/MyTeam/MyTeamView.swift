import SwiftUI
import SwiftData

/// The My team tab: every Pokémon the player owns, their starter and all
/// their catches, strongest first. Opening one shows its moves, where its
/// carried four are picked; long-pressing or swiping one offers to
/// release it, and the list animates as it goes. While anyone is hurt, a
/// Pokémon Center button at the bottom heals them all. The toolbar opens
/// Favorites and My bag.
struct MyTeamView: View {
    @Environment(\.colorScheme) private var colorScheme

    /// Highest level first, then in the order caught.
    @Query(sort: [SortDescriptor(\OwnedPokemon.level, order: .reverse), SortDescriptor(\OwnedPokemon.caughtAt)])
    private var owned: [OwnedPokemon]

    @State private var showsBag = false

    @State var viewModel: MyTeamViewModel

    var body: some View {
        NavigationStack {
            list
                .foregroundStyle(.white)
                .applyPokedexStyling(title: Tabs.myTeam.title, navColor: colorScheme == .light ? .pokedexRed : .darkGrey)
                .toolbar {
                    ToolbarItem { favorites }
                    ToolbarItem { myBag }
                }
                .safeAreaBar(edge: .bottom, content: healingCenterBar)
                .sensoryFeedback(.success, trigger: viewModel.needsHealing) { old, new in old && !new }
                .onChange(of: owned.map(\.snapshot), initial: true, updateTeam)
                .navigationDestination(item: $viewModel.selected) { member in
                    TeamMemberView(viewModel: viewModel.memberViewModel(for: member))
                }
                .confirmationDialog(
                    releaseTitle,
                    isPresented: isConfirmingRelease,
                    titleVisibility: .visible,
                    presenting: viewModel.releasing
                ) { member in
                    Button("myTeam.release", role: .destructive) {
                        viewModel.release(member)
                    }
                } message: { _ in
                    Text("myTeam.release.message")
                }
                .sheet(isPresented: $showsBag) {
                    NavigationStack {
                        MyBagView()
                    }
                    .presentationDetents([.large])
                }
        }
    }
}

// MARK: - Private
private extension MyTeamView {
    /// A plain list rather than a stack, for the swipe to release.
    var list: some View {
        List(viewModel.team, rowContent: row(for:))
            .listStyle(.plain)
            .listRowSpacing(GridLayout.two.spacing)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .sensoryFeedback(.impact(weight: .light), trigger: viewModel.selected)
    }

    /// Opens the member; long-press or swipe to release it.
    func row(for member: TeamMember) -> some View {
        Button {
            viewModel.selected = member
        } label: {
            TeamMemberRow(member: member)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .contextMenu {
            if viewModel.canRelease {
                releaseButton(for: member, role: .destructive)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if viewModel.canRelease {
                releaseButton(for: member)
                    .tint(Color.pokedexRed)
            }
        }
    }

    /// New rows from the query. Animated once the list is showing, so a
    /// release slides its row out; not the first fill, which would grow
    /// the rows in from narrow.
    func updateTeam() {
        guard !viewModel.team.isEmpty else {
            viewModel.update(owned: owned)
            return
        }
        withAnimation(DesignKit.Animation.Primitive.easeInOut25) {
            viewModel.update(owned: owned)
        }
    }

    /// Asks to confirm first, so a full swipe doesn't release at once.
    func releaseButton(for member: TeamMember, role: ButtonRole? = nil) -> some View {
        Button("myTeam.release", systemImage: "arrow.up.forward.circle", role: role) {
            viewModel.askToRelease(member)
        }
    }

    var releaseTitle: Text {
        Text("myTeam.release.title \(viewModel.releasing?.species.name.capitalized ?? "")")
    }

    /// Shown while a release waits for the player's answer.
    var isConfirmingRelease: Binding<Bool> {
        Binding(
            get: { viewModel.releasing != nil },
            set: { if !$0 { viewModel.releasing = nil } }
        )
    }

    /// The healing button, sliding in while someone needs healing. The
    /// animation is scoped to the bar: on the whole screen it also caught
    /// the list's first fill, growing the rows in from narrow.
    func healingCenterBar() -> some View {
        VStack {
            if viewModel.needsHealing {
                healingCenter
                    .padding(.bottom, DesignKit.Spacing.Primitive.s8)
                    .transition(.move(edge: .bottom).combined(with: .blurReplace))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .animation(DesignKit.Animation.Primitive.snappy20, value: viewModel.needsHealing)
    }

    /// Heals everyone, with the price of reviving the fainted ones when
    /// there are any. Shown only while someone needs it.
    var healingCenter: some View {
        HStack {
            Spacer()
            SecondaryCapsuleButton(icon: "cross.case.fill", title: healingCenterTitle, color: .white, action: viewModel.healAll)
        }
        .padding()
    }

    var healingCenterTitle: LocalizedStringKey {
        let cost = viewModel.healingCost
        return cost > 0 ? "myTeam.healingCenter.cost \(cost.pixelFormatted)" : "myTeam.healingCenter"
    }

    var favorites: some View {
        NavigationLink {
            FavoritesView()
        } label: {
            Label(Favorites.title, systemImage: Favorites.icon)
        }
        .labelStyle(.iconOnly)
    }

    var myBag: some View {
        Button(MyBag.title, systemImage: MyBag.icon, action: showBag)
            .labelStyle(.iconOnly)
    }

    func showBag() {
        showsBag = true
    }
}
