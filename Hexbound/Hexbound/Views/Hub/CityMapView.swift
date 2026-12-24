import SwiftUI

// MARK: - City Map View (horizontal scrollable panoramic hub)

struct CityMapView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    // scrollOffset removed — position indicator pill was removed
    /// How much of the map's top the hero header covers (HubView starts the map
    /// halfway down it). Labels are kept below this line: Achievements, Ranks,
    /// Gold Mine and Guild Hall had theirs under the HP bar (audit 2026-12-22).
    var labelTopInset: CGFloat = 0

    // MARK: - Quest → Building mapping (matches backend TUTORIAL_QUESTS)
    /// Maps quest IDs to the building they direct the player to
    private static let questBuildingMap: [String: String] = [
        "equip_gear": "shop",
        "win_3_pvp": "arena",
        "first_dungeon": "dungeon",
        "start_mining": "gold-mine",
        "try_tavern": "tavern",
        "explore_endgame": "battlepass",
        "join_guild": "guild-hall",
    ]

    /// Returns the building ID that has an active (incomplete) tutorial quest
    private var questTargetBuildingId: String? {
        let quests = TutorialManager.shared.tutorialQuests
        for quest in quests {
            if (!quest.isCompleted || !quest.rewardClaimed),
               let buildingId = Self.questBuildingMap[quest.questId] {
                return buildingId
            }
        }
        return nil
    }

    // Image native aspect ratio (4096×1738)
    private let imageAspect: CGFloat = 4096.0 / 1738.0

    var body: some View {
        GeometryReader { outerGeo in
            let viewHeight = outerGeo.size.height
            let terrainWidth = viewHeight * imageAspect
            let terrainSize = CGSize(width: terrainWidth, height: viewHeight)


            let skyObjects = resolvedSkyObjects(from: cache)
            let moonObjects = skyObjects.filter { $0.layer == .moon }
            let backClouds = skyObjects.filter { $0.layer == .backCloud }
            let frontClouds = skyObjects.filter { $0.layer == .frontCloud }

            ZStack {
                DarkFantasyTheme.bgPrimary.ignoresSafeArea()

                // Main scrollable map
                ScrollViewReader { mapProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        // Layer 0: Sky background
                        DarkFantasyTheme.skyNight
                            .frame(width: terrainWidth, height: viewHeight)

                        // Layer 0.5: Moon (behind everything, slowest parallax)
                        ParallaxLayer(factor: parallaxFactor(for: .moon)) {
                            ForEach(moonObjects) { obj in
                                SkyObjectView(object: obj, terrainSize: terrainSize, isMoon: true)
                            }
                        }
                        .frame(width: terrainWidth, height: viewHeight)

                        // Layer 0.7: Back clouds (behind terrain)
                        ParallaxLayer(factor: parallaxFactor(for: .backCloud)) {
                            ForEach(backClouds) { obj in
                                SkyObjectView(object: obj, terrainSize: terrainSize)
                            }
                        }
                        .frame(width: terrainWidth, height: viewHeight)

                        // Layer 1: Terrain background (scrolls at 1x)
                        Image(uiImage: HubArt.image(HubArt.terrain) ?? UIImage())
                            .resizable()
                            .interpolation(.medium)
                            .frame(width: terrainWidth, height: viewHeight)

                        // Layer 2: Lantern glow effects
                        LanternGlowLayer(terrainSize: terrainSize)

                        let layoutOverrides = cache.hubLayout
                        let buildings = applyOverrides(layoutOverrides)

                        // Layer 2.5: Chimney smoke (above terrain, below buildings),
                        // anchored to the painted chimneys of the placed sprites.
                        ChimneySmokeLayer(
                            terrainSize: terrainSize,
                            chimneys: chimneyPoints(for: buildings, terrainSize: terrainSize)
                        )

                        // Layer 3: Building sprites (images only, no labels)
                        let activeQuestBuilding = questTargetBuildingId
                        // W2.D5 — compute the cap-3 filtered badge set ONCE per
                        // frame so both the sprite layer (ForEach above) and the
                        // label layer (ForEach below) see the same result.
                        let visibleBadges = filteredBadges(for: buildings)
                        ForEach(buildings) { building in
                            let locked = isBuildinglocked(building)
                            let unlockLvl = BuildingUnlockConfig.requiredLevel(for: building.id)
                            CityBuildingView(
                                building: building,
                                terrainSize: terrainSize,
                                onTap: { tapped in
                                    if locked {
                                        if let lvl = unlockLvl {
                                            appState.showToast(
                                                "\(tapped.label) opens at Level \(lvl)",
                                                type: .info
                                            )
                                        } else {
                                            appState.showToast(
                                                "\(tapped.label) is not available right now",
                                                type: .info
                                            )
                                        }
                                    } else if let route = tapped.route {
                                        appState.mainPath.append(route)
                                    } else {
                                        appState.showToast(
                                            "\(tapped.label) is not available right now",
                                            type: .info
                                        )
                                    }
                                },
                                badge: locked ? .none : (visibleBadges[building.id] ?? .none),
                                spriteOnly: true,
                                isLocked: locked,
                                requiredLevel: (locked && building.route != nil) ? unlockLvl : nil,
                                onLockedTap: {
                                    appState.lockedPlace = LockedPlace(
                                        id: building.id,
                                        name: building.label.capitalized,
                                        art: SealedArt.name(for: building.imageName) ?? building.imageName,
                                        requiredLevel: unlockLvl,
                                        condition: unlockLvl == nil ? "Not available yet" : nil,
                                        description: PlaceLore.building(building.id)
                                    )
                                }
                            )
                            .id(building.id)
                        }

                        // Layer 3.5: Building labels (rendered ABOVE all sprites to prevent overlap)
                        ForEach(buildings) { building in
                            let rawPosX = terrainSize.width * building.relativeX
                            let posY = terrainSize.height * building.relativeY
                            let bHeight = terrainSize.height * building.relativeSize
                            let locked = isBuildinglocked(building)
                            // Clamp label X so it doesn't clip off left/right edges
                            let labelMargin: CGFloat = 60
                            // The right edge is under the hub's icon column at
                            // full pan: "DUNGEON RUSH" read "DUNGEON" (QA 2026-12-21).
                            let rightMargin = labelMargin + 76
                            // Buildings by the right edge hang their label to the
                            // left of centre: the icon column covers the right
                            // half of the screen's edge at any pan.
                            let lean: CGFloat = building.relativeX > 0.8 ? -90 : 0
                            let posX = min(max(rawPosX + lean, labelMargin), terrainSize.width - rightMargin)
                            let rawLabelY = posY - bHeight / 2 - LayoutConstants.spaceXS + building.labelYOffset * terrainSize.height + 10
                            // Half a label (~18) plus a gap under the header.
                            let minLabelY = labelTopInset + 18 + LayoutConstants.spaceSM
                            CityBuildingLabel(
                                text: building.label,
                                visible: true,
                                badge: locked ? .none : (visibleBadges[building.id] ?? .none),
                                isLocked: locked,
                                hasQuest: !locked && building.id == activeQuestBuilding
                            )
                            .position(
                                x: posX,
                                y: max(rawLabelY, minLabelY)
                            )
                            .allowsHitTesting(false)
                            .id("\(building.id)-label")
                        }

                        // Layer 4: Fog at bottom
                        FogLayer(width: terrainWidth, height: viewHeight)

                        // Layer 5: Wind particles (with gust dynamics)
                        WindParticlesLayer(width: terrainWidth, height: viewHeight)

                        // Layer 5.5: Falling leaves & embers
                        FallingLeavesLayer(width: terrainWidth, height: viewHeight)

                        // Layer 5.7: Periodic rain + lightning storm
                        StormEffectLayer(width: terrainWidth, height: viewHeight)

                        // Layer 6: Front clouds (over terrain + buildings)
                        ParallaxLayer(factor: parallaxFactor(for: .frontCloud)) {
                            ForEach(frontClouds) { obj in
                                SkyObjectView(object: obj, terrainSize: terrainSize)
                            }
                        }
                        .frame(width: terrainWidth, height: viewHeight)
                    }
                    .frame(width: terrainWidth, height: viewHeight)
                    .drawingGroup() // Flatten entire map to Metal texture — major GPU win
                    // The guided tutorial lights the Arena: a mark over its sprite,
                    // outside the flattened layer so it reports a real frame.
                    .overlay(alignment: .topLeading) {
                        if GuideManager.shared.isRunning {
                            guideArenaMark(terrainSize: terrainSize)
                        }
                    }
                    .background(ScrollBounceDisabler())
                    .background(
                        GeometryReader { innerGeo in
                            Color.clear
                                .preference(
                                    key: ScrollOffsetKey.self,
                                    value: innerGeo.frame(in: .named("hubScroll")).minX
                                )
                        }
                    )
                }
                .coordinateSpace(name: "hubScroll")
                .defaultScrollAnchor(.center)
                .scrollTargetBehavior(HubSignClearance(
                    signs: hubSignSpans(terrainWidth: terrainWidth),
                    // The behaviour also rewrites `scrollTo`, and the guide needs
                    // the Arena dead centre.
                    isEnabled: GuideManager.shared.hubFocus == nil
                ))
                // The guide's "go to the Arena" step brings the Arena to the middle.
                .onChange(of: GuideManager.shared.hubFocus) { _, focus in
                    guard focus != nil else { return }
                    withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                        mapProxy.scrollTo(Self.guideArenaMarkId, anchor: .center)
                    }
                }
                .task(id: GuideManager.shared.hubFocus) {
                    guard GuideManager.shared.hubFocus != nil else { return }
                    try? await Task.sleep(for: .milliseconds(150))
                    mapProxy.scrollTo(Self.guideArenaMarkId, anchor: .center)
                }
                }
                // scroll offset tracking removed (indicator pill removed)

                // Position indicator pill — removed per UX decision (overlaps ADVENTURES button)
            }
        }
    }

    /// Where each building's sign lies across the terrain. Widths are estimates,
    /// generous on purpose; the centre repeats the label layer's own clamp.
    private func hubSignSpans(terrainWidth: CGFloat) -> [ClosedRange<CGFloat>] {
        applyOverrides(cache.hubLayout).map { building in
            let half = CGFloat(building.label.count) * 5 + 26
            let lean: CGFloat = building.relativeX > 0.8 ? -90 : 0
            let centre = min(max(terrainWidth * building.relativeX + lean, 60), terrainWidth - 136)
            return (centre - half)...(centre + half)
        }
    }

    static let guideArenaMarkId = "guide-arena-mark"

    /// An invisible rect over the Arena sprite for the guided tutorial: it
    /// reports its frame (the lit hole) and is the map's scroll target.
    private func guideArenaMark(terrainSize: CGSize) -> some View {
        let arena = applyOverrides(cache.hubLayout).first { $0.id == "arena" }
        let side = terrainSize.height * (arena?.relativeSize ?? 0.3) * 0.9
        let cx = terrainSize.width * (arena?.relativeX ?? 0.71)
        let cy = terrainSize.height * (arena?.relativeY ?? 0.27)
        // Placed with spacers, not `.padding`: `scrollTo` centred the padded box
        // (from the map's left edge to the Arena), so the map stopped ~400 pt
        // short, the Arena was off screen and the hard veil locked every new
        // hero out of the game (QA 2026-12-22).
        return VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(width: 1, height: max(0, cy - side / 2))
            HStack(spacing: 0) {
                Color.clear.frame(width: max(0, cx - side / 2), height: 1)
                Color.clear
                    .frame(width: side, height: side)
                    .guideAnchor(GuideAnchorID.hubArena)
                    .id(Self.guideArenaMarkId)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Buildings that are locked behind level progression.
    /// Route-less placeholder surfaces stay editor-only and are filtered out
    /// before the normal hub map renders.
    private func isBuildinglocked(_ building: CityBuilding) -> Bool {
        // Defensive fallback: route-less placeholder surfaces should not appear
        // in the normal hub, but treat them as locked if they ever slip through.
        if building.route == nil { return true }
        // Level-based unlock from tutorial system
        let characterLevel = appState.currentCharacter?.level ?? 1
        return !BuildingUnlockConfig.isUnlocked(building.id, characterLevel: characterLevel)
    }

    /// Chimney tops in terrain-relative coordinates: the sprite is drawn
    /// `relativeSize` of the terrain height tall, centred on its position,
    /// with its width from the image's aspect ratio (see `CityBuildingView`).
    private func chimneyPoints(for buildings: [CityBuilding], terrainSize: CGSize) -> [CGPoint] {
        guard terrainSize.width > 0, terrainSize.height > 0 else { return [] }
        return buildings.compactMap { building in
            guard let anchor = building.chimneyAnchor,
                  let image = UIImage(named: building.imageName),
                  image.size.height > 0 else { return nil }
            let height = terrainSize.height * building.relativeSize
            let width = height * image.size.width / image.size.height
            let x = terrainSize.width * building.relativeX + (anchor.x - 0.5) * width
            let y = terrainSize.height * building.relativeY + (anchor.y - 0.5) * height
            return CGPoint(x: x / terrainSize.width, y: y / terrainSize.height)
        }
    }

    private func applyOverrides(_ overrides: [String: GameDataCache.BuildingOverride]) -> [CityBuilding] {
        let base = defaultCityBuildings.filter { $0.route != nil }
        guard !overrides.isEmpty else { return base }
        return base.map { building in
            var b = building
            if let o = overrides[building.id] {
                b.relativeX = o.x
                b.relativeY = o.y
                if let size = o.size { b.relativeSize = size }
            }
            return b
        }
    }

    // MARK: - W2.D5 Badge Pipeline

    /// Compute ALL raw badges for the unlocked buildings, then run the cap-3
    /// priority filter so the hub never renders more than three simultaneous
    /// red critical pills at once.
    ///
    /// Input order matters: ties in the cap-3 sort are resolved left-to-right
    /// in the building list, which matches the hub's layout order.
    private func filteredBadges(for buildings: [CityBuilding]) -> [String: BuildingBadge] {
        let raw: [(id: String, badge: BuildingBadge)] = buildings.compactMap { building in
            guard !isBuildinglocked(building) else { return nil }
            let badge = badgeFor(building)
            guard badge.shouldShow else { return nil }
            return (building.id, badge)
        }
        return BuildingBadge.applyCap(raw)
    }

    /// Raw badge for a single building (pre-cap). Returns `.none` when the
    /// building has nothing worth surfacing right now.
    ///
    /// W2.D5 priorities (per design doc W2_D5_BADGE_PRIORITY_DESIGN.md):
    ///   - `.critical` — claimable rewards (achievements, battlepass, gold
    ///     mine ready) + urgent social state (unread msgs / incoming duels).
    ///   - `.info`     — free attempts remaining, passive social counters.
    ///   - Dungeon "X bosses left" badge REMOVED — it's metadata, not a
    ///     call to action.
    ///
    /// Severity scales with count so the cap-3 filter prefers the building
    /// with the most rewards waiting when it has to downgrade.
    private func badgeFor(_ building: CityBuilding) -> BuildingBadge {
        switch building.id {

        // Arena — free PvP fights remaining. Useful but not urgent.
        case "arena":
            let used = appState.currentCharacter?.freePvpToday ?? 0
            let limit = cache.gameConfig?.freePvpPerDay ?? AppConstants.freePvpPerDay
            let remaining = limit - used
            guard remaining > 0 else { return .none }
            return .info("FREE \(remaining)", severity: 10 + remaining)

        // Achievements — unclaimed rewards. Actionable → critical.
        case "achievements":
            let claimable = cache.achievements.filter(\.canClaim).count
            guard claimable > 0 else { return .none }
            return .critical("\(claimable)", severity: 50 + claimable * 5)

        // Battle Pass — time-limited season rewards. Highest severity class
        // because tier expiration is the most expensive miss.
        case "battlepass":
            guard let bp = cache.battlePassData else { return .none }
            let claimable = (bp.freeRewards + bp.premiumRewards).filter {
                !$0.claimed && $0.level <= bp.currentLevel && ($0.track == "free" || bp.hasPremium)
            }.count
            guard claimable > 0 else { return .none }
            return .critical("\(claimable)", severity: 60 + claimable * 5)

        // Gold Mine — slots ready to collect. Actionable → critical.
        case "gold-mine":
            let ready = cache.goldMineSlots.filter { $0.resolvedStatus() == .ready }.count
            guard ready > 0 else { return .none }
            return .critical("READY", severity: 40 + ready * 2)

        // Guild Hall — priority depends on social state (see helper).
        case "guild-hall":
            return buildGuildHallBadge()

        // Dungeon — W2.D5: badge REMOVED. "X bosses left" is metadata, not a
        // signal the player can act on differently based on the number.

        default:
            return .none
        }
    }

    /// Guild Hall scales by what's actually waiting:
    ///   - Unread messages or incoming challenges → `.critical` (social
    ///     interaction is time-sensitive).
    ///   - Pending friend requests → `.info` (passive, no expiration pressure).
    ///     Revenges are not counted: they are taken in the Arena, and the hall
    ///     showed "5" with nothing inside (audit 2026-12-23, L15).
    ///   - Nothing → `.none`.
    private func buildGuildHallBadge() -> BuildingBadge {
        guard let social = cache.socialStatus else { return .none }

        let unreadMsg  = social.unreadMessages
        let challenges = social.pendingChallenges
        let friendReq  = social.pendingRequests

        // Critical tier — someone is waiting for a response RIGHT NOW.
        if unreadMsg > 0 || challenges > 0 {
            let total = unreadMsg + challenges
            return .critical("\(total)", severity: 55 + total * 3)
        }

        // Info tier — passive social state, no response deadline.
        if friendReq > 0 {
            return .info("\(friendReq)", severity: 15 + friendReq)
        }

        return .none
    }
}

// MARK: - Parallax Layer (reads scroll offset directly via GeometryReader)

struct ParallaxLayer<Content: View>: View {
    let factor: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        GeometryReader { geo in
            let scrollX = geo.frame(in: .named("hubScroll")).minX
            content()
                .offset(x: -scrollX * factor)
        }
    }
}

// MARK: - Sky Object View (renders a single sky object from config)

struct SkyObjectView: View {
    let object: SkyObject
    let terrainSize: CGSize
    var isMoon: Bool = false

    @State private var drift: CGFloat = 0
    @State private var shimmer: CGFloat = 0.6
    /// Secondary breathing cycle — slower, offsets primary for organic feel
    @State private var breathe: CGFloat = 0.8

    private var objectHeight: CGFloat {
        terrainSize.height * object.relativeSize
    }

    /// Combined glow intensity from two overlapping cycles
    private var glowIntensity: CGFloat {
        (shimmer * 0.6 + breathe * 0.4)
    }

    var body: some View {
        ZStack {
            if isMoon {
                // Outer halo — large, soft, responds to breathing
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                DarkFantasyTheme.moonGlowOuter1.opacity(glowIntensity * 0.28),
                                DarkFantasyTheme.moonGlowOuter2.opacity(glowIntensity * 0.14),
                                DarkFantasyTheme.moonGlowOuter3.opacity(glowIntensity * 0.05),
                                .clear
                            ],
                            center: .center,
                            startRadius: objectHeight * 0.15,
                            endRadius: objectHeight * 1.4
                        )
                    )
                    .frame(width: objectHeight * 2.8, height: objectHeight * 2.8)
                    .blendMode(.screen)

                // Inner corona — tighter, warmer
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                DarkFantasyTheme.moonGlowInner1.opacity(glowIntensity * 0.35),
                                DarkFantasyTheme.moonGlowInner2.opacity(glowIntensity * 0.12),
                                .clear
                            ],
                            center: .center,
                            startRadius: objectHeight * 0.2,
                            endRadius: objectHeight * 0.6
                        )
                    )
                    .frame(width: objectHeight * 1.3, height: objectHeight * 1.3)
                    .blendMode(.screen)
            }

            Image(object.imageName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: objectHeight)
                .opacity(isMoon ? (0.85 + glowIntensity * 0.15) : object.opacity)
        }
        // Moon subtle scale breathing (±3%)
        .scaleEffect(isMoon ? (0.97 + glowIntensity * 0.06) : 1.0)
        .offset(x: drift)
        .position(
            x: terrainSize.width * object.relativeX,
            y: terrainSize.height * object.relativeY
        )
        .allowsHitTesting(false)
        .onAppear {
            if isMoon {
                // Primary shimmer: 7-10s cycle (slow, mystical)
                withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                    shimmer = 1.0
                }
                // Secondary breathe: 12-15s cycle (even slower, offset)
                withAnimation(.easeInOut(duration: 13).repeatForever(autoreverses: true)) {
                    breathe = 1.0
                }
            }
            if object.driftSpeed > 0 {
                drift = CGFloat.random(in: -object.driftRange...object.driftRange)
                withAnimation(.linear(duration: object.driftSpeed).repeatForever(autoreverses: true)) {
                    drift = drift > 0 ? -object.driftRange : object.driftRange
                }
            }
        }
        .onDisappear {
            shimmer = 0.6
            breathe = 0.8
            drift = 0
        }
    }
}

// MARK: - Scroll Offset Preference Key (for indicator pill only)

/// The hub's icon column stands still over the map's right edge, so a pan could
/// stop with a sign half under it ("Dungeon R…", audit 2026-12-22). When the pan
/// settles, the map moves the short way that leaves no sign cut by the column.
private struct HubSignClearance: ScrollTargetBehavior {
    let signs: [ClosedRange<CGFloat>]
    /// Off while the guide steers the map: its target must land dead centre.
    let isEnabled: Bool
    /// The column, its trailing inset and a little air.
    private let column: CGFloat = 92

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        guard isEnabled else { return }
        let width = context.containerSize.width
        let limit = max(0, context.contentSize.width - width)
        let start = min(max(0, target.rect.origin.x), limit)
        guard !isClear(start, width: width) else { return }
        // Nearest clear stop, looked for both ways; none in reach = leave it.
        for step in stride(from: CGFloat(4), through: 160, by: 4) {
            for x in [start + step, start - step] where x >= 0 && x <= limit && isClear(x, width: width) {
                target.rect.origin.x = x
                return
            }
        }
    }

    private func isClear(_ x: CGFloat, width: CGFloat) -> Bool {
        let columnStart = x + width - column
        // A sign is cut when it starts left of the column and ends under it.
        return !signs.contains { $0.lowerBound < columnStart && $0.upperBound > columnStart }
    }
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Scroll Position Indicator

struct ScrollPositionIndicator: View {
    let progress: CGFloat // 0…1

    private let trackWidth: CGFloat = 60
    private let thumbWidth: CGFloat = 20
    private let height: CGFloat = 4

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(DarkFantasyTheme.textPrimary.opacity(0.2))
                .frame(width: trackWidth, height: height)
            Capsule()
                .fill(DarkFantasyTheme.textPrimary.opacity(0.5))
                .frame(width: thumbWidth, height: height)
                .offset(x: (trackWidth - thumbWidth) * progress)
        }
        .allowsHitTesting(false)
    }
}
