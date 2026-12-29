import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    private var appetiteFraction: Double {
        let target = max(viewModel.safeTotalBytes, viewModel.selectedTotalBytes)
        guard target > 0 else { return 0 }
        return min(1.0, max(0, Double(viewModel.selectedTotalBytes) / Double(target)))
    }

    var body: some View {
        // Bulletproof window-bounded HStack + VStack layout (NEVER NavigationSplitView)
        HStack(spacing: 0) {
            SidebarView(viewModel: viewModel)

            Divider()
                .overlay(TPTheme.divider)

            VStack(spacing: 0) {
                DiskHealthHeader(viewModel: viewModel)

                Divider()
                    .overlay(TPTheme.divider)

                if viewModel.showingSuccessBanner, viewModel.selectedSection != .overview, let result = viewModel.lastCleanResult {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(TPTheme.emerald)
                        Text("Nom nom! Moved \(result.formattedFreed) to Trash. Fish anything back anytime.")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Button("Fish It Back (Open Trash)") {
                            viewModel.openTrashInFinder()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        Button {
                            viewModel.dismissSuccessBanner()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(TPTheme.emerald.opacity(0.11))

                    Divider()
                        .overlay(TPTheme.divider)
                }

                // Strictly bounded main scroll/list area
                Group {
                    if viewModel.selectedSection == .overview {
                        OverviewView(viewModel: viewModel)
                    } else {
                        ItemListView(section: viewModel.selectedSection, viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()

                Divider()
                    .overlay(TPTheme.divider)

                bottomActionBar
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 960, maxWidth: .infinity, minHeight: 620, maxHeight: .infinity)
        .background(TPTheme.canvasBackground)
        .onAppear {
            if viewModel.lastScannedAt == nil && !viewModel.isScanning {
                viewModel.startScan()
            }
        }
        .sheet(isPresented: $viewModel.showingConfirmSheet) {
            ConfirmTrashSheet(viewModel: viewModel)
        }
        .overlay {
            if viewModel.isCleaning {
                ZStack {
                    Color.black.opacity(0.32)
                        .ignoresSafeArea()
                    VStack(spacing: 14) {
                        PandaMascotView(size: 56, mood: .sniffing, showBadge: false)
                        ProgressView(value: viewModel.cleanProgressFraction)
                            .progressViewStyle(.linear)
                            .tint(TPTheme.emerald)
                            .frame(width: 280)
                        Text(viewModel.cleanProgressText)
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                            .frame(maxWidth: 300)
                    }
                    .padding(26)
                    .background(TPTheme.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(TPTheme.cardBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 8)
                }
            }
        }
    }

    private var bottomActionBar: some View {
        HStack(spacing: 14) {
            // Playful "Panda Appetite" progress pill
            HStack(spacing: 10) {
                Text("APPETITE")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(TPTheme.subtleSurface)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [TPTheme.emerald, TPTheme.electricLime],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 96 * appetiteFraction)
                        .animation(.easeOut(duration: 0.22), value: appetiteFraction)
                }
                .frame(width: 96, height: 7)

                if viewModel.selectedItems.isEmpty {
                    Text("Raccoon is waiting")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(viewModel.selectedItems.count) picked · \(ByteFormat.string(from: viewModel.selectedTotalBytes))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(TPTheme.cardSurface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(
                        viewModel.selectedItems.isEmpty ? TPTheme.cardBorder : TPTheme.emerald.opacity(0.35),
                        lineWidth: 1
                    )
            )

            Spacer()

            if !viewModel.selectedItems.isEmpty {
                Button("Clear") {
                    viewModel.clearSelection()
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .disabled(viewModel.isCleaning)
            }

            Button {
                viewModel.selectSafeItems()
            } label: {
                Label("Pick Safe Snacks", systemImage: "sparkles")
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .disabled(viewModel.safeItems.isEmpty || viewModel.isScanning || viewModel.isCleaning)

            Button {
                viewModel.confirmMoveSelectedToTrash()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash.fill")
                    Text(
                        viewModel.selectedItems.isEmpty
                            ? "Feed the Panda"
                            : "Feed the Panda (\(ByteFormat.string(from: viewModel.selectedTotalBytes)))"
                    )
                    .fontWeight(.semibold)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(TPTheme.emerald)
            .controlSize(.large)
            .disabled(viewModel.selectedItems.isEmpty || viewModel.isScanning || viewModel.isCleaning)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(TPTheme.headerBackground)
    }
}
