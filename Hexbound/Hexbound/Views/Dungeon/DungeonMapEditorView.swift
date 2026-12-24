import SwiftUI

#if DEBUG

typealias AdminLayoutSnapshot = [String: [String: CGFloat]]

struct AdminLayoutSaveRequest: Encodable {
    let layout: AdminLayoutSnapshot
}

struct AdminLayoutSaveResponse: Decodable {
    let layout: AdminLayoutSnapshot?
}

// MARK: - Dungeon Map Editor Detail View (admin tool: drag dungeon nodes, save to server)

struct AdminLayoutSaveRequest: Encodable {
    let layout: AdminLayoutSnapshot
}

struct AdminLayoutSaveResponse: Decodable {
    let layout: AdminLayoutSnapshot?
}

struct DungeonMapEditorView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var dragOffsets: [String: CGSize] = [:]
    @State private var sizeOverrides: [String: CGFloat] = [:]
    @State private var selectedBuilding: String? = nil
    @State private var toastMessage: String? = nil
    @State private var isSaving = false

    // Image native aspect ratio (3535×1500)
    private let imageAspect: CGFloat = 3535.0 / 1500.0

    /// Dungeon map buildings with current server overrides applied
    private var buildings: [DungeonMapBuilding] {
        resolvedDungeonMapBuildings(from: cache)
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            GeometryReader { outerGeo in
                let viewHeight = outerGeo.size.height - 120
                let terrainWidth = viewHeight * imageAspect
                let terrainSize = CGSize(width: terrainWidth, height: viewHeight)

                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        ZStack(alignment: .topLeading) {
                            Image("bg-dungeon-map")
                                .resizable()
                                .frame(width: terrainWidth, height: viewHeight)

                            gridOverlay(terrainSize: terrainSize)

                            ForEach(buildings) { building in
                                DraggableEditorDungeonBuilding(
                                    building: building,
                                    terrainSize: terrainSize,
                                    dragOffset: dragOffsets[building.id] ?? .zero,
                                    sizeOverride: sizeOverrides[building.id],
                                    isSelected: selectedBuilding == building.id,
                                    onSelect: { selectedBuilding = building.id },
                                    onDragEnd: { newOffset in
                                        dragOffsets[building.id] = newOffset
                                    }
                                )
                            }
                        }
                        .frame(width: terrainWidth, height: viewHeight)
                    }
                    .defaultScrollAnchor(.center)

                    controlPanel(terrainSize: terrainSize)
                }
            }

            // Toast
            if let msg = toastMessage {
                VStack {
                    Spacer()
                    Text(msg)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .padding(.horizontal, LayoutConstants.spaceMD)
                        .padding(.vertical, LayoutConstants.spaceMS)
                        .background(DarkFantasyTheme.success.opacity(0.9))
                        .clipShape(Capsule())
                        .padding(.bottom, LayoutConstants.editorBottomInset)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Dungeon Map Editor")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Reset All") {
                    withAnimation {
                        dragOffsets.removeAll()
                        sizeOverrides.removeAll()
                    }
                }
                .buttonStyle(.plain)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.danger)
            }
            .noGlassPlatter()
        }
    }

    // MARK: - Grid Overlay

    @ViewBuilder
    private func gridOverlay(terrainSize: CGSize) -> some View {
        Canvas { context, size in
            let step: CGFloat = 0.1
            var x: CGFloat = 0
            while x <= 1.0 {
                let px = x * size.width
                var path = Path()
                path.move(to: CGPoint(x: px, y: 0))
                path.addLine(to: CGPoint(x: px, y: size.height))
                context.stroke(path, with: .color(DarkFantasyTheme.textPrimary.opacity(0.08)), lineWidth: 0.5)
                x += step
            }
            var y: CGFloat = 0
            while y <= 1.0 {
                let py = y * size.height
                var path = Path()
                path.move(to: CGPoint(x: 0, y: py))
                path.addLine(to: CGPoint(x: size.width, y: py))
                context.stroke(path, with: .color(DarkFantasyTheme.textPrimary.opacity(0.08)), lineWidth: 0.5)
                y += step
            }
        }
        .frame(width: terrainSize.width, height: terrainSize.height)
        .allowsHitTesting(false)
    }

    // MARK: - Control Panel

    @ViewBuilder
    private func controlPanel(terrainSize: CGSize) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Selected object info
            if let sel = selectedBuilding,
               let building = buildings.first(where: { $0.id == sel }) {
                let offset = dragOffsets[sel] ?? .zero
                let finalX = building.relativeX + offset.width / terrainSize.width
                let finalY = building.relativeY + offset.height / terrainSize.height
                let currentSize = sizeOverrides[sel] ?? building.relativeSize

                HStack {
                    Text(building.label)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Spacer()
                    Text("(\(String(format: "%.2f", finalX)), \(String(format: "%.2f", finalY))) S: \(String(format: "%.2f", currentSize))")
                        .font(DarkFantasyTheme.debugMono)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }

                // Size controls
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button {
                        sizeOverrides[sel] = max(0.05, currentSize - 0.02)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(DarkFantasyTheme.section)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                    .buttonStyle(.scalePress)
                    .accessibilityLabel("Decrease terrain size")

                    Slider(
                        value: Binding(
                            get: { currentSize },
                            set: { sizeOverrides[sel] = $0 }
                        ),
                        in: 0.05...0.40,
                        step: 0.01
                    )
                    .tint(DarkFantasyTheme.gold)

                    Button {
                        sizeOverrides[sel] = min(0.40, currentSize + 0.02)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(DarkFantasyTheme.section)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                    .buttonStyle(.scalePress)
                    .accessibilityLabel("Increase terrain size")
                }
            } else {
                Text("Tap a dungeon to select, drag to move")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }

            // Save to server
            Button {
                Task { await saveToServer(terrainSize: terrainSize) }
            } label: {
                HStack {
                    if isSaving {
                        HexPulseLoader(.compact)
                            .progressViewStyle(CircularProgressViewStyle(tint: DarkFantasyTheme.textPrimary))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "icloud.and.arrow.up.fill")
                    }
                    Text("Save to Server")
                }
            }
            .buttonStyle(.primary)
            .disabled(isSaving)

            // Copy to clipboard
            Button {
                exportCoordinates(terrainSize: terrainSize)
            } label: {
                HStack {
                    Image(systemName: "doc.on.clipboard")
                    Text("Copy to Clipboard")
                }
            }
            .buttonStyle(.secondary)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.vertical, LayoutConstants.spaceSM)
        .background(DarkFantasyTheme.bgSecondary)
        // Toast padding at line 75 uses 140 (screen-specific large offset) — keep as-is
    }

    // MARK: - Save to Server

    private func saveToServer(terrainSize: CGSize) async {
        isSaving = true
        defer { isSaving = false }

        // Build final overrides
        var overrides: [String: GameDataCache.BuildingOverride] = [:]
        var layout: [String: [String: CGFloat]] = [:]
        for building in buildings {
            let offset = dragOffsets[building.id] ?? .zero
            let finalX = building.relativeX + offset.width / terrainSize.width
            let finalY = building.relativeY + offset.height / terrainSize.height
            let finalSize = sizeOverrides[building.id] ?? building.relativeSize
            overrides[building.id] = GameDataCache.BuildingOverride(x: finalX, y: finalY, size: finalSize)
            layout[building.id] = ["x": finalX, "y": finalY, "size": finalSize]
        }

        // 1. Update local cache FIRST
        cache.cacheDungeonMapLayout(overrides)
        dragOffsets.removeAll()
        sizeOverrides.removeAll()

        // 2. Try to persist to server
        do {
            let _: AdminLayoutSaveResponse = try await APIClient.shared.post(
                APIEndpoints.adminDungeonMapLayout,
                body: AdminLayoutSaveRequest(layout: layout)
            )
            showToast("Saved to server!")
        } catch {
            showToast("Saved locally (server sync failed)")
            print("[DungeonMapEditor] API error: \(error.localizedDescription)")
        }
    }

    // MARK: - Export to Clipboard

    private func exportCoordinates(terrainSize: CGSize) {
        var output = "\n// MARK: - Updated Dungeon Map Positions\n\n"
        for building in buildings {
            let offset = dragOffsets[building.id] ?? .zero
            let finalX = building.relativeX + offset.width / terrainSize.width
            let finalY = building.relativeY + offset.height / terrainSize.height
            let finalSize = sizeOverrides[building.id] ?? building.relativeSize
            output += "    // \(building.label)\n"
            output += "    relativeX: \(String(format: "%.2f", finalX)),\n"
            output += "    relativeY: \(String(format: "%.2f", finalY)),\n"
            output += "    relativeSize: \(String(format: "%.2f", finalSize)),\n\n"
        }
        print(output)
        UIPasteboard.general.string = output
        showToast("Copied to clipboard")
    }

    private func showToast(_ message: String) {
        withAnimation { toastMessage = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation { toastMessage = nil }
        }
    }
}

// MARK: - Draggable Editor Dungeon Building

struct DraggableEditorDungeonBuilding: View {
    let building: DungeonMapBuilding
    let terrainSize: CGSize
    let dragOffset: CGSize
    var sizeOverride: CGFloat? = nil
    let isSelected: Bool
    let onSelect: () -> Void
    let onDragEnd: (CGSize) -> Void

    @State private var currentDrag: CGSize = .zero

    private var effectiveSize: CGFloat {
        sizeOverride ?? building.relativeSize
    }

    private var buildingHeight: CGFloat {
        terrainSize.height * effectiveSize
    }

    private var finalX: CGFloat {
        building.relativeX + (dragOffset.width + currentDrag.width) / terrainSize.width
    }
    private var finalY: CGFloat {
        building.relativeY + (dragOffset.height + currentDrag.height) / terrainSize.height
    }

    var body: some View {
        let baseX = terrainSize.width * building.relativeX
        let baseY = terrainSize.height * building.relativeY

        VStack(spacing: LayoutConstants.space2XS) {
            Text("\(building.id) (\(String(format: "%.2f", finalX)), \(String(format: "%.2f", finalY)))")
                .font(DarkFantasyTheme.debugMonoSmall)
                .bold()
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .padding(.horizontal, LayoutConstants.spaceXS)
                .padding(.vertical, LayoutConstants.space2XS)
                .background(isSelected ? DarkFantasyTheme.danger.opacity(0.8) : DarkFantasyTheme.bgAbyss.opacity(0.7))
                .cornerRadius(LayoutConstants.radiusXS)

            if UIImage(named: building.imageName) != nil {
                Image(building.imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: buildingHeight)
            } else {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(isSelected ? DarkFantasyTheme.danger.opacity(0.4) : building.glowColor.opacity(0.3))
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                            .stroke(isSelected ? DarkFantasyTheme.danger : building.glowColor, lineWidth: 2)
                    )
                    .overlay(
                        VStack(spacing: LayoutConstants.spaceXS) {
                            GameGlyph(building.fallbackIcon)
                                .font(DarkFantasyTheme.section)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                            Text(building.label)
                                .font(DarkFantasyTheme.body.bold())
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                        }
                    )
                    .frame(width: buildingHeight * 0.7, height: buildingHeight)
            }
        }
        .overlay(
            isSelected ?
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .stroke(DarkFantasyTheme.danger, lineWidth: 2)
                    .padding(-LayoutConstants.spaceXS)
            : nil
        )
        .position(
            x: baseX + dragOffset.width + currentDrag.width,
            y: baseY + dragOffset.height + currentDrag.height
        )
        .simultaneousGesture(
            TapGesture().onEnded { onSelect() }
        )
        .simultaneousGesture(
            DragGesture()
                .onChanged { value in
                    currentDrag = value.translation
                    onSelect()
                }
                .onEnded { value in
                    let newOffset = CGSize(
                        width: dragOffset.width + value.translation.width,
                        height: dragOffset.height + value.translation.height
                    )
                    currentDrag = .zero
                    onDragEnd(newOffset)
                }
        )
    }
}

#endif
