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
        section.safetyFilter?.color ?? TPTheme.emerald
    }

    var body: some View {
        // Plain bounded HStack — NEVER HSplitView
        HStack(spacing: 0) {
            // Left: Filterable item list
            VStack(spacing: 0) {
                sectionHeader

                Divider()
                    .overlay(TPTheme.divider)

                if filteredItems.isEmpty {
                    emptyState
                } else {
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 5) {
                            ForEach(filteredItems) { item in
                                CleanupItemRow(
                                    item: item,
                                    maxBytes: maxItemBytes,
                                    isChecked: viewModel.isSelected(item),
                                    isInspected: viewModel.inspectedItemID == item.id,
                                    onToggleCheck: { viewModel.toggleSelection(for: item) },
                                    onInspect: { viewModel.inspectedItemID = item.id }
                                )
                            }
                        }
                        .padding(12)
                    }
                }
            }
            .frame(minWidth: 390, maxWidth: .infinity, maxHeight: .infinity)
            .background(TPTheme.canvasBackground)

            Divider()
                .overlay(TPTheme.divider)

            // Right: Panda Safety Inspection panel
            ItemInspectorView(
                item: viewModel.inspectedItem ?? filteredItems.first,
                viewModel: viewModel
            )
            .frame(width: 348)
            .frame(maxHeight: .infinity)
        }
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

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(sectionAccent.opacity(0.14))
                        .frame(width: 32, height: 32)
                    Image(systemName: section.systemImage)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(sectionAccent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(section.pandaSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(filteredItems.count) \(filteredItems.count == 1 ? "item" : "items")")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(TPTheme.subtleSurface)
                    .clipShape(Capsule())
            }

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
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(TPTheme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(TPTheme.cardBorder, lineWidth: 1)
                )

                Picker("Sort", selection: $viewModel.sortOrder) {
                    ForEach(SortOrder.allCases) { order in
                        Text(order.rawValue).tag(order)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .frame(width: 126)

                if section == .safe && !filteredItems.isEmpty {
                    Button("Select All") {
                        viewModel.selectSafeItems()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(TPTheme.headerBackground)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            PandaMascotView(size: 56, mood: .hungry, showBadge: false)
            Text(viewModel.searchText.isEmpty ? "Nothing found in \(section.title)" : "No matches for \"\(viewModel.searchText)\"")
                .font(.headline)
            Text(
                viewModel.searchText.isEmpty
                    ? "Your Mac is clean in this category."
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
            // Left inspected indicator bar
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(isInspected ? item.safety.color : Color.clear)
                .frame(width: 3, height: 34)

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
                                .foregroundStyle(.white)
                        }
                    }
                }
                .buttonStyle(.plain)
                .help(isChecked ? "Unselect item" : "Select item to move to Trash")
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(TPTheme.amber.opacity(0.14))
                        .frame(width: 20, height: 20)
                    Image(systemName: "terminal")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(TPTheme.amber)
                }
                .help("Guided cleanup — inspect for the safe Terminal command")
            }

            // Icon tile
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(item.safety.color.opacity(0.12))
                    .frame(width: 32, height: 32)
                Image(systemName: item.systemImage)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(item.safety.color)
            }

            // Title & summary
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !item.allowsTrash {
                        Text("GUIDED")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(TPTheme.amber.opacity(0.16))
                            .foregroundStyle(TPTheme.amber)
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
                    .font(.callout.weight(.bold).monospacedDigit())
                    .foregroundStyle(.primary)
                ProportionalSizeBar(
                    bytes: item.sizeBytes,
                    maxBytes: maxBytes,
                    color: item.safety.color,
                    width: 66,
                    height: 4.5
                )
            }
            .frame(minWidth: 74, alignment: .trailing)
        }
        .padding(.vertical, 9)
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .contentShape(Rectangle())
        .onTapGesture(perform: onInspect)
        .tpHoverRow(isSelected: isInspected, accent: item.safety.color, cornerRadius: 10)
    }
}
