import SwiftUI

struct ItemListView: View {
    let section: SidebarSection
    @ObservedObject var viewModel: AppViewModel

    private var filteredItems: [CleanupItem] {
        viewModel.items(for: section)
    }

    private var maxItemBytes: Int64 {
        filteredItems.map(\.sizeBytes).max() ?? 1
    }

    private var sectionAccent: Color {
        section.safetyFilter?.color ?? TPTheme.acid
    }

    var body: some View {
        VStack(spacing: 14) {
            banner
            // Plain bounded HStack, NEVER HSplitView
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    filters
                    if filteredItems.isEmpty {
                        emptyState
                    } else {
                        ScrollView(.vertical, showsIndicators: true) {
                            LazyVStack(spacing: 2) {
                                ForEach(filteredItems) { item in
                                    CleanupItemRow(
                                        item: item,
                                        maxBytes: maxItemBytes,
                                        isChecked: viewModel.isSelected(item),
                                        isInspected: viewModel.inspectedItemID == item.id,
                                        onToggleCheck: {
                                            viewModel.sounds.play(viewModel.isSelected(item) ? .spit : .pick)
                                            viewModel.toggleSelection(for: item)
                                        },
                                        onInspect: { viewModel.inspect(item) }
                                    )
                                }
                            }
                            .padding(6)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(TPTheme.cardSurface))
                            // Keeps the last row clear of the floating bar
                            .padding(.bottom, viewModel.selectedItems.isEmpty ? 0 : 76)
                        }
                    }
                }
                .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)

                ItemInspectorView(
                    item: viewModel.inspectedItem ?? filteredItems.first,
                    viewModel: viewModel
                )
                .frame(width: 330)
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        // The title bar already leaves a gap above
        .padding([.horizontal, .bottom], 14)
        .background(TPTheme.canvasBackground)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if viewModel.inspectedItemID == nil || !filteredItems.contains(where: { $0.id == viewModel.inspectedItemID }) {
                viewModel.inspectedItemID = filteredItems.first?.id
            }
        }
        .onChange(of: section) { _, _ in
            viewModel.inspectedItemID = filteredItems.first?.id
        }
    }

    private var banner: some View {
        HStack(alignment: .bottom, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(section.title)
                    .font(TPFont.poster(50))
                    .frame(height: 48)
                Text(section.pandaSubtitle)
                    .font(.system(size: 14, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520, alignment: .leading)
            }
            Spacer(minLength: 0)
            if section == .safe && !viewModel.safeItems.isEmpty {
                Button("Pick all") { viewModel.selectSafeItems() }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true, dimmed: viewModel.isScanning))
                    .disabled(viewModel.isScanning)
            }
            if section == .checkFirst && viewModel.checkFirstItems.contains(where: \.allowsTrash) {
                Button("Go through them as cards") { viewModel.openSection(.sniffTest) }
                    .buttonStyle(ChunkyButtonStyle(kind: .soot, large: true))
            }
        }
        .foregroundStyle(TPTheme.soot)
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(sectionAccent))
    }

    private var filters: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Filter by name or folder…", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.callout)
                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear the filter")
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(TPTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            Picker("Sort", selection: $viewModel.sortOrder) {
                ForEach(SortOrder.allCases) { order in
                    Text(order.rawValue).tag(order)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 126)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            LogoTile(size: 84)
            Text(viewModel.searchText.isEmpty ? "Nothing here" : "No matches for \"\(viewModel.searchText)\"")
                .font(.headline)
            Text(
                viewModel.searchText.isEmpty
                    ? "He got to it first."
                    : "Try clearing the filter box above."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CleanupItemRow: View {
    let item: CleanupItem
    let maxBytes: Int64
    let isChecked: Bool
    let isInspected: Bool
    let onToggleCheck: () -> Void
    let onInspect: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            // Tactile checkbox or guided-only icon
            if item.allowsTrash {
                Button(action: onToggleCheck) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isChecked ? item.safety.color : Color.clear)
                            .frame(width: 20, height: 20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(isChecked ? item.safety.color : Color.secondary.opacity(0.45), lineWidth: 1.5)
                            )
                        if isChecked {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(TPTheme.soot)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(isChecked ? "Unselect item" : "Select item to move to Trash")
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(TPTheme.subtleSurface)
                        .frame(width: 20, height: 20)
                    Image(systemName: "terminal")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(TPTheme.mustardText)
                }
                .help("Guided cleanup. Click the row for the safe Terminal command")
            }

            // Icon tile
            ItemTile(symbol: item.systemImage, color: item.safety.color)

            // Title & summary
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !item.allowsTrash {
                        Text("Guided")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(TPTheme.subtleSurface)
                            .foregroundStyle(.secondary)
                            .clipShape(Capsule())
                    }
                }
                Text(item.oneLineSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Size readout + proportional size bar
            VStack(alignment: .trailing, spacing: 4) {
                Text(item.formattedSize)
                    .font(TPFont.title(16))
                    .foregroundStyle(.primary)
                ProportionalSizeBar(
                    bytes: item.sizeBytes,
                    maxBytes: maxBytes,
                    color: item.safety.color,
                    width: 66,
                    height: 6
                )
            }
            .frame(minWidth: 74, alignment: .trailing)
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture(perform: onInspect)
        .tpHoverRow(isSelected: isInspected, accent: item.safety.color, cornerRadius: 10)
    }
}
