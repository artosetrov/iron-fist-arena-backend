import SwiftUI

/// IntegratedCharacterCard — THE single reusable portrait + equipment card.
///
/// ## Why this exists
/// Previously we had two parallel cards — `HeroIntegratedCard` (own hero, Inventory tab)
/// and `OpponentIntegratedCard` (leaderboard detail + character profile). They drifted
/// (DS tokens, animations, premium ornaments) and visual parity was broken.
///
/// Per project rule #1 — **component reusability everywhere** — both are now replaced
/// by this one generic component. Hero card was the reference; Opponent is built from
/// the exact same building blocks with slot-driven variability.
///
/// ## Variability model
/// - `display`: anything conforming to `CharacterDisplay` (Character OR OpponentProfile)
/// - `portraitInfo`: ViewBuilder slot rendered inside the portrait **below the class tag**
///     - Hero call site → `CharacterPortraitXPInfo`
///     - Opponent call site → `CharacterPortraitRankInfo`
///     - No extra info → `EmptyPortraitInfo`
///
/// Anything else (XP, rank, rating, prestige, stat points, gold, gems) that differs
/// between call sites is injected through those slots — never baked into the component.
///
/// ## What it draws
/// - Adaptive grid sized via `GeometryReader` (no hardcoded width from `UIScreen`)
/// - The portrait cell is `HeroDollPortrait` (2026-12-18): the hero stands in the
///   painted frame he wears (`display.portraitFrameKey`, the standard arch when he
///   wears none), level on a gold seal, class on an iron stud, name on the iron
///   ribbon, the class line, the `portraitInfo` slot, then the HP bar (2026-12-27, Art:
///   HP under the avatar; the footer that held it is gone)
/// - Low HP: the window reddens and the frame's glow pulses (`glowPulse`)
/// - Uses `ItemCardView` for every slot — painted slots, no manual re-inventions
@MainActor
struct IntegratedCharacterCard<Display: CharacterDisplay, PortraitInfo: View>: View {
    // MARK: - Inputs

    let display: Display
    let equippedItems: [Item]

    var onTapPortrait: (() -> Void)? = nil
    var onTapSlot: ((Item) -> Void)? = nil
    /// Tap on an empty slot (slot key, e.g. "helmet"). When set, empty slots
    /// show a "+" and lead to the Shop instead of doing nothing.
    var onTapEmptySlot: ((String) -> Void)? = nil
    /// The hero's own screen (2026-12-27): no card and no framed portrait, the big
    /// hero stands behind the slots (`HeroStage`) and the middle carries his name.
    var stage: HeroSlotsStage? = nil
    /// Overrides the room the hero stands in (a try-on). Nil = his own hall
    /// (`display.heroHallKey`: by level, or the one he wears).
    var backdrop: String? = nil

    @ViewBuilder var portraitInfo: () -> PortraitInfo

    // MARK: - Body

    var body: some View {
        if stage != nil {
            equipmentGrid
                .padding(.horizontal, LayoutConstants.spaceMS)
        } else {
            card
        }
    }

    private var card: some View {
        VStack(spacing: 0) {
            // ═══ EQUIPMENT GRID ═══
            equipmentGrid
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.top, LayoutConstants.heroCardPadding)
                .padding(.bottom, LayoutConstants.spaceMS)
        }
        // The hall is painted 9:16, taller than the card: clipping hides what
        // sticks out above and below, but it still took the touches there (the
        // guest banner over the card was dead to taps, 2026-12-23).
        .background { cardBackground.allowsHitTesting(false) }
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.heroCardRadius)
                .stroke(DarkFantasyTheme.bgCardBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.heroCardRadius))
    }

    @ViewBuilder
    private var cardBackground: some View {
        let hall = backdrop ?? HeroHall.asset(display.heroHallKey)
        if UIImage(named: hall) != nil {
            ZStack {
                Image(hall)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .clipped()
                // Slots stay readable: the room falls into shadow at the top,
                // around the edges and at the foot; the alcove behind the
                // portrait keeps its firelight.
                // Darker room so the worn gear carries the eye (Art, 2026-12-21).
                DarkFantasyTheme.bgAbyss.opacity(0.32)
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.3),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.3), location: 0.7),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                RadialGradient(
                    colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.55)],
                    center: UnitPoint(x: 0.5, y: 0.4),
                    startRadius: 80, endRadius: 320
                )
                HallFirelight()
            }
            .accessibilityHidden(true)
        } else {
            RoundedRectangle(cornerRadius: LayoutConstants.heroCardRadius)
                .fill(DarkFantasyTheme.bgCardGradient)
        }
    }

    // MARK: - Equipment Grid (GeometryReader for precise adaptive layout)

    /// Aspect ratio for the equipment grid (width / height). Same math as the old
    /// HeroIntegratedCard — ensures the grid sizes consistently across call sites.
    private var aspectRatioForGrid: CGFloat {
        let refW: CGFloat = 400
        let slotGap = LayoutConstants.heroSlotGap
        let cw = (refW - 3 * slotGap) / 4
        let height = 3 * cw + 2 * slotGap + slotGap + cw
        return refW / height
    }

    private func gridCellWidth(in containerWidth: CGFloat) -> CGFloat {
        (containerWidth - 3 * LayoutConstants.heroSlotGap) / 4
    }

    private var equipmentGrid: some View {
        GeometryReader { geo in
            let containerW = geo.size.width
            let slotGap = LayoutConstants.heroSlotGap
            let cw = gridCellWidth(in: containerW)
            // Portrait = exactly 2 cells + 1 gap (centered in grid)
            let portraitW = 2 * cw + slotGap
            let portraitH = 3 * cw + 2 * slotGap

            VStack(spacing: slotGap) {
                // Top: 3 left | portrait (2-col) | 3 right
                HStack(alignment: .top, spacing: slotGap) {
                    VStack(spacing: slotGap) {
                        equipSlot("helmet", size: cw)
                        equipSlot("chest", size: cw)
                        equipSlot("legs", size: cw)
                    }
                    .frame(width: cw)

                    if let stage {
                        stagePlate(stage, size: CGSize(width: portraitW, height: portraitH), fullWidth: containerW)
                            .zIndex(1)
                    } else {
                        characterPortrait(width: portraitW, height: portraitH)
                    }

                    VStack(spacing: slotGap) {
                        equipSlot("amulet", size: cw)
                        equipSlot("gloves", size: cw)
                        equipSlot("boots", size: cw)
                    }
                    .frame(width: cw)
                }

                // Bottom: Ring, Weapon, Relic, Belt
                HStack(spacing: slotGap) {
                    equipSlot("ring", size: cw, index: 0)
                    equipSlot("weapon", size: cw)
                    equipSlot("relic", size: cw)
                    equipSlot("belt", size: cw)
                }
            }
        }
        .aspectRatio(aspectRatioForGrid, contentMode: .fit)
    }

    // MARK: - Character Portrait (the hero in the frame he wears)

    private func characterPortrait(width: CGFloat, height: CGFloat) -> some View {
        HeroDollPortrait(
            name: display.characterName,
            characterClass: display.characterClass,
            avatar: display.avatar,
            level: display.level,
            frameKey: display.portraitFrameKey,
            isLowHp: display.hpPercentage < 0.25,
            prestige: display.prestigeLevel,
            seed: display.id,
            hp: .init(current: display.currentHp, max: display.maxHp),
            size: CGSize(width: width, height: height),
            info: portraitInfo
        )
        .onTapGesture { onTapPortrait?() }
    }

    /// Name, class and XP on the big hero's chest; a tap on him opens his looks.
    private func stagePlate(_ stage: HeroSlotsStage, size: CGSize, fullWidth: CGFloat) -> some View {
        HeroStagePlate(
            name: display.characterName,
            characterClass: display.characterClass,
            level: display.level,
            prestige: display.prestigeLevel,
            size: size,
            gains: stage.gains,
            fullWidth: fullWidth,
            info: portraitInfo
        )
        .onTapGesture { onTapPortrait?() }
        .accessibilityAction(named: "Change appearance") { onTapPortrait?() }
    }

    // MARK: - Equipment Slot

    private func findEquippedItem(slot: String, index: Int = 0) -> Item? {
        switch slot {
        case "ring":
            let rings = equippedItems.filter {
                $0.equippedSlot == "ring" || $0.equippedSlot == "ring2" || ($0.equippedSlot == nil && $0.itemType == .ring)
            }
            return index < rings.count ? rings[index] : nil
        default:
            return equippedItems.first { item in
                // Backend is the source of truth when it's set.
                if let explicit = item.equippedSlot {
                    return explicit == slot
                }
                // Fallback for items with nil equippedSlot (e.g. fresh
                // optimistic equip before the server response lands):
                // match ONLY the canonical primary slot for this item
                // type. BUG-59 (QA 2026-04-10): previously a weapon with
                // nil slot matched both "weapon" and "relic" (universal
                // off-hand accepts "weapon"), so one equip rendered two
                // identical swords.
                return Self.canonicalPrimarySlot(for: item.itemType.rawValue) == slot
            }
        }
    }

    /// Walks `EquipmentViewModel.slotOrder` and returns the first slot
    /// whose `slotAccepts` list contains the given item type. Used as
    /// the single "home" slot for items whose `equippedSlot` is nil.
    private static func canonicalPrimarySlot(for itemType: String) -> String? {
        for candidate in EquipmentViewModel.slotOrder {
            let accepted = EquipmentViewModel.slotAccepts[candidate] ?? [candidate]
            if accepted.contains(itemType) {
                return candidate
            }
        }
        return nil
    }

    @ViewBuilder
    private func equipSlot(_ slot: String, size: CGFloat, index: Int = 0) -> some View {
        if let stage {
            let isPicked = stage.picked == slot
            let isBetter = stage.better.contains(slot)
            slotCell(slot, size: size, index: index)
                .background {
                    if isBetter { HeroSlotLight(side: size) }
                }
                .overlay(alignment: .topLeading) {
                    if isBetter {
                        ItemSlotMark(kind: .better, size: size * ItemSlotLayout.mark)
                            .offset(x: -size * ItemSlotLayout.markOut, y: -size * ItemSlotLayout.markOut)
                    }
                }
                .overlay { if isPicked { ItemSlotCorners(side: size) } }
                .flightAnchor(HeroSlotsStage.anchor(slot))
                .colorMultiply(stage.picked == nil || isPicked ? .white : DarkFantasyTheme.worldChained)
                .animation(MotionConstants.snappy, value: stage.picked)
        } else {
            slotCell(slot, size: size, index: index)
        }
    }

    @ViewBuilder
    private func slotCell(_ slot: String, size: CGFloat, index: Int) -> some View {
        let item = findEquippedItem(slot: slot, index: index)
        let slotAsset = EquipmentViewModel.slotAssets[slot]

        if let item, item.id != stage?.arriving {
            ItemCardView(
                item: item,
                context: .equipment(slotAsset: slotAsset)
            ) {
                onTapSlot?(item)
            }
            .frame(width: size, height: size)
            // Worn gear sits in its own light: a warm pool in the rarity's
            // colour behind the slot, so it reads before the empty ones.
            .background {
                RadialGradient(
                    colors: [DarkFantasyTheme.rarityGlow(for: item.rarity).opacity(0.55), .clear],
                    center: .center, startRadius: size * 0.1, endRadius: size * 0.78
                )
                .frame(width: size * 1.5, height: size * 1.5)
                .blendMode(.plusLighter)
                .allowsHitTesting(false)
            }
            // a worn item answers to the same name as in the bag: a repair's
            // coins fly here
            .flightAnchor(FlightAnchors.inventoryCell(item.id))
        } else {
            ItemCardView(
                rarity: .common,
                imageKey: nil,
                imageUrl: nil,
                fallbackIcon: "",
                context: .equipment(slotAsset: slotAsset)
            ) { }
            .frame(width: size, height: size)
            // The "+" button over it carries the slot's name; the bare cell
            // read a second "Empty slot" to VoiceOver (audit 2026-12-22).
            .accessibilityHidden(onTapEmptySlot != nil)
            // Empty slots step back into the dark.
            .opacity(0.72)
            .overlay {
                // QA 2026-12-16: empty slots were dead taps. With a handler they
                // carry a "+" and open the Shop on the right tab.
                if let onTapEmptySlot {
                    Button { onTapEmptySlot(slot) } label: {
                        Color.clear
                            .contentShape(Rectangle())
                            .overlay(alignment: .bottomTrailing) {
                                Image(decorative: "slot-plus")
                                    .resizable()
                                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                                    .opacity(0.85)
                                    .padding(size * 0.14)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Empty \(emptySlotName(slot)) slot")
                    .accessibilityHint(stage?.better.contains(slot) == true ? "Shows what fits it in the bag" : "Opens the Shop")
                }
            }
        }
    }
}

/// "ring2" → "ring", "helmet" → "helmet" — for VoiceOver on empty slots.
private func emptySlotName(_ slot: String) -> String {
    slot.trimmingCharacters(in: .decimalDigits)
}

/// A soft green light behind a slot the bag can better.
private struct HeroSlotLight: View {
    let side: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLit = false

    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.18)
            .fill(DarkFantasyTheme.success.opacity(0.34))
            .padding(-side * 0.06)
            .blur(radius: side * 0.07)
            .opacity(isLit || reduceMotion ? 1 : 0.4)
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(MotionConstants.pulse) { isLit = true }
            }
            .onDisappear { isLit = false }
    }
}

/// Torchlight breathing in the hero's hall: two warm pools, high left and right,
/// flickering on uneven beats, and a soft glow round the portrait's alcove.
private struct HallFirelight: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            Canvas { g, size in
                func flicker(_ seed: Double) -> Double {
                    0.72 + 0.14 * sin(t * 7.3 + seed) + 0.09 * sin(t * 13.1 + seed * 2.1) + 0.05 * sin(t * 2.2 + seed * 0.7)
                }
                let ember = DarkFantasyTheme.gateEmber
                let pools: [(CGPoint, CGFloat, Double)] = [
                    (CGPoint(x: size.width * 0.08, y: size.height * 0.12), size.width * 0.42, 0.0),
                    (CGPoint(x: size.width * 0.92, y: size.height * 0.12), size.width * 0.42, 2.4),
                    (CGPoint(x: size.width * 0.5, y: size.height * 0.36), size.width * 0.38, 4.1),
                ]
                for (c, r, seed) in pools {
                    let a = (seed == 4.1 ? 0.16 : 0.22) * flicker(seed)
                    let rr = r * CGFloat(0.94 + 0.06 * flicker(seed + 1))
                    g.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)),
                           with: .radialGradient(Gradient(colors: [ember.opacity(a), ember.opacity(a * 0.35), .clear]),
                                                 center: c, startRadius: 0, endRadius: rr))
                }
            }
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
