import SwiftUI
import SwiftData
import PokeBattleKit

/// Battle ("Gym") tab root. Shows nearby trainers via MultipeerConnectivity.
/// Tapping a trainer invites them; on connect a sheet walks both
/// players through pokemon + move selection before launching the battle.
///
/// The battle is pushed from this stack (not from the sheet), so the sheet
/// dismisses itself on launch and popping back from the battle returns both
/// devices to the lobby.
struct MultiplayerSetupView: View {
    @State var viewModel: MultiplayerSetupViewModel

    var body: some View {
        NavigationStack {
            MultiplayerDiscoveryView(viewModel: viewModel)
                .applyPokedexStyling(title: Tabs.battle.title)
                .foregroundStyle(.white)
                .task { viewModel.startListening() }
                .onAppear(perform: viewModel.startDiscovery)
                .onDisappear(perform: viewModel.stopDiscovery)
                .animation(DesignKit.Animation.Primitive.default, value: viewModel.phase)
                .sheet(isPresented: $viewModel.showPicker, onDismiss: viewModel.pickerDismissed) {
                    MultiplayerPickerSheet(viewModel: viewModel)
                }
                .navigationDestination(item: $viewModel.launch) { launch in
                    BattleView(viewModel: launch.viewModel, rematch: launch.viewModel)
                }
                .onChange(of: viewModel.launch) { _, new in
                    if new == nil, viewModel.phase == .launching {
                        viewModel.returnToLobby()
                    }
                }
                .alert(
                    "multiplayer.invite.title",
                    isPresented: Bindable(viewModel.nearby).isShowingInvitation,
                    presenting: viewModel.nearby.pendingInvitation
                ) { _ in
                    Button("multiplayer.invite.accept", role: .confirm, action: viewModel.acceptInvitation)
                    Button("multiplayer.invite.decline", role: .cancel, action: viewModel.nearby.declineInvitation)
                } message: { invite in
                    Text(
                        "multiplayer.invite.message \(invite.peerName)"
                    )
                }
                .alert(
                    "global.error",
                    isPresented: $viewModel.isShowingError,
                    presenting: viewModel.errorMessage
                ) { _ in
                    Button("global.ok") { viewModel.dismissError() }
                } message: { message in
                    Text(message)
                }
        }
    }
}

// MARK: - Discovery

/// Nearby-trainer list or empty/connecting state. Separate View struct so
/// peer list and invite changes don't re-evaluate the lobby's modifier chain.
private struct MultiplayerDiscoveryView: View {
    var viewModel: MultiplayerSetupViewModel

    var body: some View {
        Group {
            if viewModel.nearby.peers.isEmpty {
                VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                    Spacer()
                    if viewModel.phase == .connecting {
                        PixelSpinner(text: "multiplayer.connecting")
                            .frame(maxWidth: .infinity)
                    } else {
                        Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: DesignKit.Spacing.Primitive.s24, height: DesignKit.Spacing.Primitive.s24)
                        Text("multiplayer.noTrainers")
                    }
                    Spacer()
                }
                .foregroundStyle(.secondary)
                .font(.pixel14)
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
                        Label("multiplayer.nearbyTrainers", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.pixel12)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, DesignKit.Spacing.Primitive.s16)
                        ForEach(viewModel.nearby.peers) { peer in
                            let isInvited = viewModel.nearby.invitedPeer == peer
                            Button {
                                viewModel.invite(peer)
                            } label: {
                                HStack {
                                    if isInvited {
                                        PixelSpinner()
                                    } else {
                                        Image(systemName: "person.fill")
                                            .frame(width: DesignKit.Spacing.Primitive.s24, height: DesignKit.Spacing.Primitive.s24)
                                    }
                                    Text(peer.name)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.secondary)
                                }
                                .font(.pixel14)
                                .padding(DesignKit.Spacing.Primitive.s16)
                                .frame(maxWidth: .infinity)
                                .background(Color.cardBackground)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.phase == .connecting)
                        }
                    }
                    .padding(.vertical, DesignKit.Spacing.Primitive.s16)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Picker Sheet

/// Modal sheet for pokemon + move selection after connecting to a peer.
private struct MultiplayerPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Pokemon.id) private var allPokemon: [Pokemon]

    var viewModel: MultiplayerSetupViewModel
    @State private var selectedForMoves: Pokemon?

    var body: some View {
        NavigationStack {
            PokemonPickerGrid(pokemon: allPokemon) { pokemon in
                viewModel.selectPokemon(pokemon)
                selectedForMoves = pokemon
            }
            .applyPokedexStyling(title: "multiplayer.pickFighter", navColor: .darkGrey)
            .foregroundStyle(.white)
            .interactiveDismissDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel, action: dismiss.callAsFunction)
                }
            }
            .navigationDestination(item: $selectedForMoves) { pokemon in
                MultiplayerMovePickerView(viewModel: viewModel, pokemon: pokemon)
            }
        }
        .modifier(PickerSheetAutoDismiss(viewModel: viewModel))
    }
}

/// Dismisses the picker sheet on launch or error. Isolated in a modifier so
/// `phase` / `errorMessage` changes don't re-evaluate the picker grid.
private struct PickerSheetAutoDismiss: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    var viewModel: MultiplayerSetupViewModel

    func body(content: Content) -> some View {
        content
            .onChange(of: viewModel.phase) { _, newPhase in
                if newPhase == .launching {
                    dismiss()
                }
            }
            .onChange(of: viewModel.errorMessage) { _, error in
                if error != nil { dismiss() }
            }
    }
}

// MARK: - Move Picker

/// Separate View struct so `@Observable` tracking works through
/// `navigationDestination`. Wraps shared `MoveLoadoutView` with
/// multiplayer-specific button and waiting state.
private struct MultiplayerMovePickerView: View {
    var viewModel: MultiplayerSetupViewModel
    let pokemon: Pokemon

    var body: some View {
        MoveLoadoutView(
            pokemon: pokemon,
            moveSelection: viewModel.handshake.selection,
            typeChart: viewModel.handshake.typeChart,
            isDisabled: viewModel.phase == .waitingForOpponent
        ) {
            submitButton
        }
        .applyPokedexStyling(title: "loadout.title", navColor: .darkGrey)
        .foregroundStyle(.white)
    }
}

// MARK: - Private
private extension MultiplayerMovePickerView {
    var submitButton: some View {
        let sel = viewModel.handshake.selection
        let ready = viewModel.handshake.selectedPokemon != nil && sel.isFull
        return PrimaryCapsuleButton(
            icon: "bolt.fill",
            title: "multiplayer.ready",
            loadingTitle: "battleLog.waitingForOpponent",
            isEnabled: ready,
            isLoading: viewModel.phase == .waitingForOpponent,
            action: viewModel.submitLoadout
        )
        .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
        .padding(.bottom, DesignKit.Spacing.Primitive.s8)
    }
}
