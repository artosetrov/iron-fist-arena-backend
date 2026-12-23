import SwiftUI

// MARK: - Dungeon Map View (horizontal scrollable panoramic dungeon map)

struct DungeonMapView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var lastNavigation = Date.distantPast

    /// Optional closures for when presented as a fullScreenCover (from Adventures button).
    /// When nil, falls back to standard NavigationStack behavior.
    var onBack: (() -> Void)? = nil
    var onNavigate: ((AppRoute) -> Void)? = nil

    // Image native aspect ratio (3535×1500)
    private let imageAspect: CGFloat = 3535.0 / 1500.0

    /// The map's foot under the CASTLE button (the hub's or our own). The ground
    /// runs to the screen's edge there (Art, 2026-12-23: "the picture has to go
    /// all the way down"), the signs stay above it.
    private static let buttonCover = LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM + 52

    /// Character level for lock/unlock logic
    private var characterLevel: Int {
        appState.currentCharacter?.level ?? 1
    }

    /// Dungeon progress: dungeonSlug → bossesDefeated
    private var progress: [String: Int] {
        cache.dungeonProgress
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            GeometryReader { outerGeo in
                let viewHeight = outerGeo.size.height
                let terrainWidth = viewHeight * imageAspect
                // The dungeons are laid out half the button's strip shorter than the
                // ground: at full height the bottom row sank behind the button, and
                // on an SE its signs ran into the row above.
                let terrainSize = CGSize(width: terrainWidth, height: viewHeight - Self.buttonCover / 2)
                let signFloor = viewHeight - Self.buttonCover

                ZStack {
                    // Main scrollable map — fills entire screen
                    // Initial scroll position centers on the next available dungeon
                    // Land the next dungeon ~40 % from the left, clear of the hub's
                    // right-hand button column that hid its name plate
                    // (QA 2026-12-20, B33). The anchor puts content point x at
                    // viewport point x, so solve for the offset instead.
                    let viewWidth = outerGeo.size.width
                    let anchorX: CGFloat = {
                        guard let rel = nextDungeon?.relativeX, terrainWidth > viewWidth else { return 0 }
                        let a = (rel * terrainWidth - 0.4 * viewWidth) / (terrainWidth - viewWidth)
                        return min(1, max(0, a))
                    }()
                    ScrollView(.horizontal, showsIndicators: false) {
                        ZStack(alignment: .topLeading) {
                            // Layer 0: Dark background
                            DarkFantasyTheme.bgAbyss
                                .frame(width: terrainWidth, height: viewHeight)

                            // Layer 1: Terrain background
                            Image(uiImage: HubArt.image(HubArt.dungeonTerrain) ?? UIImage())
                                .resizable()
                                .frame(width: terrainWidth, height: viewHeight)

                            // Layer 2: Dungeon buildings
                            let buildings = resolvedDungeonMapBuildings(from: cache)
                            let nextId = nextDungeon?.id
                            ForEach(buildings) { building in
                                DungeonMapBuildingView(
                                    building: building,
                                    terrainSize: terrainSize,
                                    signFloor: signFloor,
                                    isLocked: isDungeonLocked(building, in: buildings),
                                    isCompleted: isDungeonCompleted(building.id),
                                    isNext: building.id == nextId,
                                    requiredLevel: building.minLevel,
                                    lockCaption: lockCaption(building, in: buildings),
                                    onTap: { tapped in
                                        navigateToDungeon(tapped)
                                    },
                                    onLockedTap: { tapped in
                                        HapticManager.light()
                                        appState.lockedPlace = lockedPlace(tapped, in: buildings)
                                    }
                                )
                                .id(building.id)
                            }

                            // Layer 2.5: the signs, over every sprite.
                            ForEach(buildings) { building in
                                DungeonMapBuildingView(
                                    building: building,
                                    terrainSize: terrainSize,
                                    signFloor: signFloor,
                                    isLocked: isDungeonLocked(building, in: buildings),
                                    isCompleted: isDungeonCompleted(building.id),
                                    isNext: building.id == nextId,
                                    requiredLevel: building.minLevel,
                                    lockCaption: lockCaption(building, in: buildings),
                                    onTap: { _ in },
                                    layer: .sign
                                )
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            }

                            // Layer 3: Fog at bottom
                            FogLayer(width: terrainWidth, height: viewHeight)
                        }
                        .frame(width: terrainWidth, height: viewHeight)
                        .background(ScrollBounceDisabler())
                    }
                    .defaultScrollAnchor(UnitPoint(x: anchorX, y: 0.5))
                }
            }
            .ignoresSafeArea()

            // Dungeon unlock ceremony — plays "X UNSEALED" reveal when a
            // new dungeon on the overland map just became available after
            // the player cleared the previous one.
            DungeonUnlockCeremonyHost()
                .allowsHitTesting(!appState.pendingDungeonUnlocks.isEmpty)

            // CASTLE button — when pushed on mainPath (no onBack), show a floating back button
            if onBack == nil {
                VStack {
                    Spacer()
                    Button {
                        HapticManager.selection()
                        appState.mainPath = NavigationPath()
                    } label: {
                        HStack(spacing: LayoutConstants.spaceSM) {
                            Image("ui-arrow-up")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                            Text("Castle")
                                .font(DarkFantasyTheme.section)
                        }
                        .frame(width: 200)
                        .padding(.horizontal, LayoutConstants.spaceMS)
                        .padding(.vertical, LayoutConstants.spaceSM)
                    }
                    .buttonStyle(.compactPrimary)
                    .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
                }
            }
        }
        .ignoresSafeArea()
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Next Dungeon (first uncompleted or first locked)

    /// The next dungeon the player should tackle: first uncompleted unlocked, or first locked.
    private var nextDungeon: DungeonMapBuilding? {
        let buildings = resolvedDungeonMapBuildings(from: cache).sorted { $0.sortOrder < $1.sortOrder }
        // First: find first unlocked but not completed
        if let next = buildings.first(where: { !isDungeonLocked($0, in: buildings) && !isDungeonCompleted($0.id) }) {
            return next
        }
        // Fallback: first locked dungeon
        return buildings.first(where: { isDungeonLocked($0, in: buildings) })
    }

    // MARK: - Helpers

    /// Sequential unlock: a dungeon is locked only if its predecessor hasn't been completed.
    /// The first dungeon uses level requirement as a gate.
    private func isDungeonLocked(_ building: DungeonMapBuilding, in buildings: [DungeonMapBuilding]) -> Bool {
        let sorted = buildings.sorted { $0.sortOrder < $1.sortOrder }
        guard let idx = sorted.firstIndex(where: { $0.id == building.id }) else { return true }

        if idx == 0 {
            // First dungeon: only locked by level
            return characterLevel < building.minLevel
        }

        // All others: locked until previous dungeon is completed
        let prev = sorted[idx - 1]
        return !isDungeonCompleted(prev.id)
    }

    /// What actually keeps a dungeon shut. The first one is gated by level;
    /// every other one by clearing the one before it — the pill said "LV 35"
    /// to a level-50 hero who still couldn't enter (QA 2026-12-20, B32).
    private func previousDungeon(_ building: DungeonMapBuilding, in buildings: [DungeonMapBuilding]) -> DungeonMapBuilding? {
        let sorted = buildings.sorted { $0.sortOrder < $1.sortOrder }
        guard let idx = sorted.firstIndex(where: { $0.id == building.id }), idx > 0 else { return nil }
        return sorted[idx - 1]
    }

    private func lockCaption(_ building: DungeonMapBuilding, in buildings: [DungeonMapBuilding]) -> String? {
        if let prev = previousDungeon(building, in: buildings), !isDungeonCompleted(prev.id) {
            return "CLEAR \(prev.label)"
        }
        return nil
    }

    /// The card a sealed dungeon opens: its description, levels and bosses.
    private func lockedPlace(_ building: DungeonMapBuilding, in buildings: [DungeonMapBuilding]) -> LockedPlace {
        let info = cache.cachedDungeonList()?.first { $0.id == building.id }
        var condition: String?
        if let prev = previousDungeon(building, in: buildings), !isDungeonCompleted(prev.id) {
            condition = "Clear \(prev.label) first"
        }
        var facts: [String] = []
        if let info {
            facts.append("LV \(info.minLevel)–\(info.maxLevel)")
            if info.totalBosses > 0 { facts.append("\(info.totalBosses) BOSSES") }
        }
        return LockedPlace(
            id: building.id,
            name: building.label,
            art: SealedArt.name(for: building.imageName) ?? building.imageName,
            requiredLevel: building.minLevel,
            condition: condition,
            description: info?.description ?? "A dungeon sealed by old magic. Few who entered came back the same.",
            facts: facts,
            isDungeon: true
        )
    }

    private func lockMessage(_ building: DungeonMapBuilding, in buildings: [DungeonMapBuilding]) -> String {
        if let prev = previousDungeon(building, in: buildings), !isDungeonCompleted(prev.id) {
            return "Clear \(prev.label) to unseal \(building.label)"
        }
        return "\(building.label) opens at level \(building.minLevel)"
    }

    private func isDungeonCompleted(_ dungeonId: String) -> Bool {
        guard let defeated = progress[dungeonId] else { return false }
        // Use actual boss count from cached dungeon list, fallback to 10
        let totalBosses = cache.cachedDungeonList()?.first(where: { $0.id == dungeonId })?.totalBosses ?? 10
        return defeated >= totalBosses
    }

    private func navigateToDungeon(_ building: DungeonMapBuilding) {
        // One push per tap: a second tap while the trail slides in pushed a
        // second trail, and Back then landed on a stale one (B57).
        let now = Date()
        guard now.timeIntervalSince(lastNavigation) > 0.8 else { return }
        lastNavigation = now
        // Set the selected dungeon context, then open its trail map (the
        // bosses on the road); dungeons without trail art go straight to
        // the room.
        appState.selectedDungeonId = building.id
        let route: AppRoute = DungeonTrailConfig.config(for: building.id) != nil ? .dungeonTrail : .dungeonRoom
        if let onNavigate {
            onNavigate(route)
        } else {
            appState.mainPath.append(route)
        }
    }
}

// Note: DungeonMapCoverView removed — dungeon map is now embedded in HubView
// with slide transition. Navigation handled by HubView's dungeonPath NavigationStack.
