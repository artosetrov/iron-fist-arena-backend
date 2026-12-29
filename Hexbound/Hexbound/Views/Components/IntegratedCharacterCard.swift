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
/// - The middle carries the name, the class and the `portraitInfo` slot (`HeroStagePlate`)
///   on the chest of the big hero: he stands behind the whole screen (`HeroStage`,
///   2026-12-27), so the card has no room, no frame and no portrait of its own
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
    /// What the slots show besides the gear; a rival's show nothing more.
    var stage = HeroSlotsStage()

    @ViewBuilder var portraitInfo: () -> PortraitInfo

    // MARK: - Body

    var body: some View {
        equipmentGrid
            .padding(.horizontal, LayoutConstants.spaceMS)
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

                    stagePlate(size: CGSize(width: portraitW, height: portraitH), fullWidth: containerW)
                        .zIndex(1)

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

    /// The words on the big hero's chest; a tap on your own opens his looks.
    @ViewBuilder
    private func stagePlate(size: CGSize, fullWidth: CGFloat) -> some View {
        let plate = HeroStagePlate(
            name: display.characterName,
            characterClass: display.characterClass,
            level: display.level,
            prestige: display.prestigeLevel,
            size: size,
            gains: stage.gains,
            fullWidth: fullWidth,
            info: portraitInfo
        )
        if let onTapPortrait {
            plate
                .onTapGesture(perform: onTapPortrait)
                .accessibilityAction(named: "Change appearance", onTapPortrait)
        } else {
            plate
        }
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

    private func equipSlot(_ slot: String, size: CGFloat, index: Int = 0) -> some View {
        let isPicked = stage.picked == slot
        let isBetter = stage.better.contains(slot)
        return slotCell(slot, size: size, index: index)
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
    }

    @ViewBuilder
    private func slotCell(_ slot: String, size: CGFloat, index: Int) -> some View {
        let item = findEquippedItem(slot: slot, index: index)
        let slotAsset = EquipmentViewModel.slotAssets[slot]

        if let item, item.id != stage.arriving {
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
            let goal = onTapEmptySlot == nil ? nil : stage.goals[slot]
            ItemCardView(
                rarity: .common,
                imageKey: nil,
                imageUrl: nil,
                fallbackIcon: "",
                context: .equipment(slotAsset: slotAsset, goal: goal)
            ) { }
            .frame(width: size, height: size)
            // The "+" button over it carries the slot's name; the bare cell
            // read a second "Empty slot" to VoiceOver (audit 2026-12-22).
            .accessibilityHidden(onTapEmptySlot != nil)
            // Empty slots step back into the dark; one with a goal is there to be read.
            .opacity(goal == nil ? 0.72 : 1)
            .overlay {
                // QA 2026-12-16: empty slots were dead taps. With a handler they
                // carry a "+" and open the Shop on the right tab.
                if let onTapEmptySlot {
                    Button { onTapEmptySlot(slot) } label: {
                        Color.clear
                            .contentShape(Rectangle())
                            .overlay(alignment: goal == nil ? .bottomTrailing : .topTrailing) {
                                Image(decorative: "slot-plus")
                                    .resizable()
                                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                                    .opacity(0.85)
                                    .padding(size * 0.14)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Empty \(emptySlotName(slot)) slot")
                    .accessibilityValue(goal?.spoken ?? "")
                    .accessibilityHint(stage.better.contains(slot) ? "Shows what fits it in the bag" : "Opens the Shop")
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
