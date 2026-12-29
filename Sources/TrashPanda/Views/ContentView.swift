import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    private var showsList: Bool {
        [.safe, .checkFirst, .personal].contains(viewModel.selectedSection)
    }

    var body: some View {
        // Bulletproof window-bounded HStack + VStack layout (NEVER NavigationSplitView)
        HStack(spacing: 0) {
            SidebarView(viewModel: viewModel, diary: viewModel.diary, sounds: viewModel.sounds)

            VStack(spacing: 0) {
                if showsList {
                    DiskHealthHeader(viewModel: viewModel, diary: viewModel.diary)
                    TPTheme.divider.frame(height: 1)
                }

                Group {
                    switch viewModel.selectedSection {
                    case .overview:
                        OverviewView(viewModel: viewModel)
                    case .safe, .checkFirst, .personal:
                        ItemListView(section: viewModel.selectedSection, viewModel: viewModel)
                    case .sniffTest:
                        SniffTestView(viewModel: viewModel, session: viewModel.sniffTest, diary: viewModel.diary)
                    case .den:
                        DenView(viewModel: viewModel, diary: viewModel.diary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                if showsList {
                    TPTheme.divider.frame(height: 1)
                    bottomActionBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 980, maxWidth: .infinity, minHeight: 640, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
        .onAppear {
            if viewModel.lastScannedAt == nil && !viewModel.isScanning {
                viewModel.startScan()
            }
        }
        .sheet(isPresented: $viewModel.showingConfirmSheet) {
            ConfirmTrashSheet(viewModel: viewModel, diary: viewModel.diary)
        }
        .overlay {
            if let feast = viewModel.feast {
                FeastView(feast: feast, viewModel: viewModel, diary: viewModel.diary)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.feast?.id)
    }

    private var bottomActionBar: some View {
        let nothingPicked = viewModel.selectedItems.isEmpty
        let busy = viewModel.isScanning || viewModel.isCleaning
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(nothingPicked ? "The can is empty" : "\(ByteFormat.string(from: viewModel.selectedTotalBytes)) in the can")
                    .font(TPFont.title(18))
                    .contentTransition(.numericText())
                Text(nothingPicked
                     ? "Tick something to feed him"
                     : "\(viewModel.selectedItems.count) \(viewModel.selectedItems.count == 1 ? "item" : "items") picked")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .animation(TPTheme.spring, value: viewModel.selectedTotalBytes)
            Spacer()
            if !nothingPicked {
                Button("Spit it out") { viewModel.clearSelection() }
                    .buttonStyle(ChunkyButtonStyle())
                    .help("Unpick everything")
            }
            Button("Pick all Safe Snacks") { viewModel.selectSafeItems() }
                .buttonStyle(ChunkyButtonStyle(dimmed: viewModel.safeItems.isEmpty || busy))
                .disabled(viewModel.safeItems.isEmpty || busy)
            Button("Feed the panda") { viewModel.confirmMoveSelectedToTrash() }
                .buttonStyle(ChunkyButtonStyle(kind: .acid, large: true, dimmed: nothingPicked || busy))
                .disabled(nothingPicked || busy)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(TPTheme.headerBackground)
    }
}
