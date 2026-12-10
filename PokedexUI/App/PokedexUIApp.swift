import SwiftUI
import SwiftData

/// App entry point. Injects the composition root and installs its
/// `ModelContainer`, so every view's `@Query` and `\.modelContext` read the
/// same store that `PokedexStore` writes to in the background.
///
/// Xcode runs the app to host SwiftUI previews. There it shows nothing and
/// builds nothing: no on-disk store, no first-launch Pokédex download, no
/// nearby-player search. Previews bring their own data (`PreviewSamples`).
@main
struct PokedexUIApp: App {
    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.isRunningForPreviews {
                EmptyView()
            } else {
                LiveRoot()
            }
        }
    }
}

/// The app as it runs: the live composition root around `RootView`.
private struct LiveRoot: View {
    private let container = AppContainer.live

    var body: some View {
        RootView()
            .environment(\.container, container)
            .modelContainer(container.modelContainer)
    }
}

extension ProcessInfo {
    /// Xcode is running the app to host SwiftUI previews.
    var isRunningForPreviews: Bool {
        environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}

/// Root view that wires up the composition root to the main content, and
/// starts loading the battle catalogue at launch through the injected
/// container. A failed load is ignored here: the loadout screen loads again
/// before a battle (it's safe to call repeatedly) and shows the error if it
/// still fails.
private struct RootView: View {
    @Environment(\.container) private var container
    @Environment(\.viewModels) private var viewModels

    var body: some View {
        RootTabView(viewModel: viewModels.pokedex(), multiplayerSetup: viewModels.multiplayerSetup())
            .task { try? await container.battleCatalog.load() }
    }
}
