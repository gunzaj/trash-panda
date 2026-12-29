import SwiftUI

struct DiskHealthHeader: View {
    @ObservedObject var viewModel: AppViewModel

    private var heroStatText: String {
        if viewModel.isCleaning {
            return "Tossing…"
        }
        if viewModel.justCleaned, let result = viewModel.lastCleanResult {
            return result.formattedFreed
        }
        if viewModel.isScanning {
            return "Sniffing…"
        }
        if viewModel.lastScannedAt == nil {
            return "Ready"
        }
        return ByteFormat.string(from: viewModel.safeTotalBytes)
    }

    private var heroStatColor: Color {
        if viewModel.justCleaned { return TPTheme.electricLime }
        if viewModel.isScanning || viewModel.isCleaning { return TPTheme.amber }
        if viewModel.safeTotalBytes > 0 { return TPTheme.emerald }
        return .primary
    }

    private var deadpanLine: String {
        if viewModel.isCleaning {
            return viewModel.cleanProgressText.isEmpty ? "Hauling junk to Trash…" : viewModel.cleanProgressText
        }
        if viewModel.justCleaned, let result = viewModel.lastCleanResult {
            if result.movedCount == 0 {
                return "Nothing budged. Everything stayed put."
            }
            return "Nom nom. Moved \(result.formattedFreed) to Trash — undo anytime."
        }
        if viewModel.isScanning {
            return viewModel.scanStatusMessage
        }
        if viewModel.scanWasCancelled && viewModel.lastScannedAt == nil {
            return "Scan paused. The raccoon got distracted."
        }
        if viewModel.lastScannedAt == nil {
            return "Ready to sniff out caches, logs, and forgotten junk."
        }
        if viewModel.safeTotalBytes > 0 {
            return "Found \(ByteFormat.string(from: viewModel.safeTotalBytes)) of pure junk. Let me at it."
        }
        return "Spotless. I'm starving here."
    }

    // Segmented fractions of total disk capacity
    private var totalBytesDouble: Double {
        max(1, Double(viewModel.diskStats.totalBytes))
    }

    private var safeFraction: Double {
        guard viewModel.diskStats.totalBytes > 0 else { return 0 }
        return min(viewModel.diskStats.usedFraction, Double(viewModel.safeTotalBytes) / totalBytesDouble)
    }

    private var chewyFraction: Double {
        guard viewModel.diskStats.totalBytes > 0 else { return 0 }
        let remaining = max(0, viewModel.diskStats.usedFraction - safeFraction)
        return min(remaining, Double(viewModel.checkFirstTotalBytes) / totalBytesDouble)
    }

    private var otherUsedFraction: Double {
        max(0, viewModel.diskStats.usedFraction - safeFraction - chewyFraction)
    }

    private var freeSpaceColor: Color {
        let freeRatio = 1.0 - viewModel.diskStats.usedFraction
        if freeRatio < 0.12 { return .red }
        if freeRatio < 0.22 { return TPTheme.amber }
        return TPTheme.emerald
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                PandaMascotView(size: 52, mood: viewModel.pandaMood)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(heroStatText)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(heroStatColor)

                        if viewModel.isScanning || viewModel.isCleaning {
                            ProgressView()
                                .controlSize(.small)
                        } else if viewModel.safeTotalBytes > 0 && !viewModel.justCleaned {
                            Text("SAFE SNACKS")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(TPTheme.emerald.opacity(0.14))
                                .foregroundStyle(TPTheme.emerald)
                                .clipShape(Capsule())
                        }
                    }

                    Text(deadpanLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                if viewModel.isScanning {
                    Button {
                        viewModel.cancelScan()
                    } label: {
                        Label("Cancel Scan", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .disabled(viewModel.isCleaning)
                } else {
                    Button {
                        viewModel.startScan()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                                .font(.callout.weight(.semibold))
                            Text("Scan Again")
                                .font(.callout.weight(.medium))
                            Text("⌘R")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(TPTheme.subtleSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .disabled(viewModel.isCleaning)
                }
            }

            // Segmented Macintosh HD storage bar
            VStack(alignment: .leading, spacing: 7) {
                GeometryReader { proxy in
                    let totalW = max(1, proxy.size.width)
                    let otherW = totalW * otherUsedFraction
                    let safeW = safeFraction > 0 ? max(4, totalW * safeFraction) : 0
                    let chewyW = chewyFraction > 0 ? max(4, totalW * chewyFraction) : 0

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(TPTheme.subtleSurface)

                        HStack(spacing: 1.5) {
                            if otherW > 0 {
                                Rectangle()
                                    .fill(TPTheme.slateBar.opacity(0.85))
                                    .frame(width: max(0, min(totalW, otherW)))
                            }
                            if safeW > 0 {
                                Rectangle()
                                    .fill(TPTheme.emerald)
                                    .frame(width: min(max(0, totalW - otherW), safeW))
                            }
                            if chewyW > 0 {
                                Rectangle()
                                    .fill(TPTheme.amber)
                                    .frame(width: min(max(0, totalW - otherW - safeW), chewyW))
                            }
                        }
                        .clipShape(Capsule())
                        .animation(.easeInOut(duration: 0.35), value: viewModel.diskStats.usedFraction)
                        .animation(.easeInOut(duration: 0.35), value: viewModel.safeTotalBytes)
                    }
                }
                .frame(height: 10)

                // Crisp mini-legend
                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Image(systemName: "internaldrive")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(viewModel.diskStats.volumeName)
                            .font(.caption.weight(.semibold))
                        Text("· \(viewModel.diskStats.formattedUsed) / \(viewModel.diskStats.formattedTotal)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    legendDot(color: TPTheme.slateBar, label: "Other")
                    legendDot(color: TPTheme.emerald, label: "Safe \(ByteFormat.string(from: viewModel.safeTotalBytes))")
                    legendDot(color: TPTheme.amber, label: "Chewy \(ByteFormat.string(from: viewModel.checkFirstTotalBytes))")

                    Spacer()

                    Text("\(viewModel.diskStats.formattedFree) free")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(freeSpaceColor)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(TPTheme.headerBackground)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
