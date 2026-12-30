import AppKit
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
                Group {
                    switch viewModel.selectedSection {
                    case .overview:
                        OverviewView(viewModel: viewModel)
                    case .safe, .checkFirst, .personal:
                        ItemListView(section: viewModel.selectedSection, viewModel: viewModel)
                    case .sniffTest:
                        SniffTestView(viewModel: viewModel, session: viewModel.sniffTest)
                    case .den:
                        DenView(viewModel: viewModel, diary: viewModel.diary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .overlay(alignment: .bottom) {
                    if showsList && !viewModel.selectedItems.isEmpty {
                        pickedBar.transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(Motion.reduced ? nil : TPTheme.spring, value: viewModel.selectedItems.isEmpty)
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.refreshTrash()
        }
        .sheet(isPresented: $viewModel.showingConfirmSheet) {
            ConfirmTrashSheet(viewModel: viewModel)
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

    /// Floats over the lists once something is picked.
    private var pickedBar: some View {
        let busy = viewModel.isScanning || viewModel.isCleaning
        let count = viewModel.selectedItems.count
        return HStack(spacing: 10) {
            Text("\(ByteFormat.string(from: viewModel.selectedTotalBytes)) picked")
                .font(TPFont.poster(26))
                .contentTransition(.numericText())
                .animation(TPTheme.spring, value: viewModel.selectedTotalBytes)
            Text("\(count) \(count == 1 ? "item" : "items")").font(.system(size: 13, weight: .semibold))
            Spacer()
            Button("Spit it out") {
                viewModel.clearSelection()
                viewModel.sounds.play(.spit)
            }
            .buttonStyle(ChunkyButtonStyle(kind: .onBlaze, large: true, dimmed: busy))
            .disabled(busy)
            .help("Unpick everything")
            Button("Review and swallow") { viewModel.confirmMoveSelectedToTrash() }
                .buttonStyle(ChunkyButtonStyle(kind: .acid, large: true, dimmed: busy))
                .disabled(busy)
        }
        .foregroundStyle(TPTheme.bone)
        .padding(.leading, 20)
        .padding(.trailing, 11)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(TPTheme.soot))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }
}
