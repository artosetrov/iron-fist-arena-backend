import SwiftUI

// MARK: - The gate's shelf of heroes

/// The heroes at the gate as wooden pieces on a stone shelf, in place of the row of
/// round faces on one smoked plate (2026-12-26, Art: "everything is stuck together,
/// the plus is not custom, the faces are small"; he picked the figurines, "the name
/// on a plate and the level in a circle, like a notification").
///
/// A piece is the hero's `Character.figurineAsset`, by race and class. On the shelf's
/// edge under it is a kit plate with his name (smoke; gold for the chosen one) and his
/// level on the red stud at the plate's corner (`fk-stud`, the tabs' counter). The way
/// to the forge is the hooded piece with no race and no class
/// (`Character.plainFigurine`) under the painted plus. Nothing here moves by itself.
struct GateRosterShelf: View {
    let heroes: [Character]
    /// A slot is still free: the hooded piece stands last.
    let showsForge: Bool
    /// The deck's position: a hero's id or `forgeID`.
    let selection: String?
    let forgeID: String
    /// Smaller pieces on a short phone, so the card keeps its room.
    var compact = false
    let onSelect: (String) -> Void

    var body: some View {
        let metrics = GateRosterMetrics(compact: compact)
        GeometryReader { geo in
            let count = heroes.count + (showsForge ? 1 : 0)
            let slots = metrics.slots(count: count, in: geo.size.width)
            ZStack(alignment: .bottom) {
                Image(decorative: "slot-shelf")
                    .resizable(capInsets: EdgeInsets(top: 6, leading: 8, bottom: 4, trailing: 8), resizingMode: .stretch)
                    .frame(
                        width: min(geo.size.width, slots.total + GateRosterMetrics.shelfOverhang * 2),
                        height: GateRosterMetrics.shelfLip + GateRosterMetrics.plateHeight + GateRosterMetrics.shelfFoot
                    )
                    .depthShadow(.panel)
                HStack(alignment: .bottom, spacing: GateRosterMetrics.gap) {
                    ForEach(heroes) { hero in
                        let chosen = selection == hero.id
                        Button { onSelect(hero.id) } label: {
                            GateRosterSlot(
                                piece: hero.figurineAsset,
                                caption: hero.characterName,
                                level: hero.level,
                                isChosen: chosen,
                                isForge: false,
                                width: chosen ? slots.chosen : slots.plain,
                                pieceWidth: chosen ? min(metrics.chosenPiece, slots.chosen) : min(metrics.plainPiece, slots.plain)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(hero.characterName), level \(hero.level)")
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                    if showsForge {
                        let chosen = selection == forgeID
                        Button { onSelect(forgeID) } label: {
                            GateRosterSlot(
                                piece: Character.plainFigurine,
                                caption: "New Hero",
                                level: nil,
                                isChosen: chosen,
                                isForge: true,
                                width: chosen ? slots.chosen : slots.plain,
                                pieceWidth: chosen ? min(metrics.chosenPiece, slots.chosen) : min(metrics.plainPiece, slots.plain)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Forge a new hero")
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
                .padding(.bottom, GateRosterMetrics.shelfFoot)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .frame(height: metrics.height)
        .animation(MotionConstants.spring, value: selection)
    }
}

// MARK: - Geometry

/// The shelf's sizes, in points. The figurines share one canvas (`Assets.xcassets/Figurines`,
/// 104×144 pt): the base's bottom edge is at 93.1 % of its height.
struct GateRosterMetrics {
    static let pieceAspect: CGFloat = 432.0 / 312.0
    static let baseLine: CGFloat = 0.931
    /// The hooded piece (`rush2-map-hero`) is drawn on a narrower canvas: width ÷ height.
    static let hoodedAspect: CGFloat = 173.0 / 288.0
    static let gap: CGFloat = LayoutConstants.spaceXS
    /// A name plate; the shelf's edge is as tall, with its top face above and a foot below.
    static let plateHeight: CGFloat = 24
    static let shelfLip: CGFloat = 9
    static let shelfFoot: CGFloat = 2
    /// How far the shelf runs past the first and the last piece.
    static let shelfOverhang: CGFloat = LayoutConstants.spaceSM
    /// With few heroes a slot does not grow wider than this.
    static let widestSlot: CGFloat = 96

    /// A piece's width; the chosen one is bigger.
    let plainPiece: CGFloat
    let chosenPiece: CGFloat

    init(compact: Bool) {
        plainPiece = compact ? 48 : 60
        chosenPiece = compact ? 62 : 78
    }

    var height: CGFloat {
        (chosenPiece * Self.pieceAspect * Self.baseLine).rounded(.up) + Self.plateHeight + Self.shelfFoot
    }

    /// Every slot the same width, the chosen one wider by what its piece gains;
    /// five of them still fit the narrowest phone.
    func slots(count: Int, in width: CGFloat) -> (plain: CGFloat, chosen: CGFloat, total: CGFloat) {
        let n = CGFloat(max(1, count))
        let extra = chosenPiece - plainPiece
        let room = width - Self.gap * (n - 1) - extra
        let plain = max(1, min(Self.widestSlot, (room / n).rounded(.down)))
        return (plain, plain + extra, plain * n + extra + Self.gap * (n - 1))
    }
}

// MARK: - One piece on its plate

private struct GateRosterSlot: View {
    let piece: String
    let caption: String
    /// nil for the way to the forge.
    let level: Int?
    let isChosen: Bool
    let isForge: Bool
    let width: CGFloat
    let pieceWidth: CGFloat

    private var family: ForgedPlateFamily { isChosen ? .gold : .smoke }

    var body: some View {
        let pieceHeight = (pieceWidth * GateRosterMetrics.pieceAspect).rounded()
        VStack(spacing: 0) {
            figure(height: pieceHeight)
                // The frame ends at the base's bottom edge; the canvas's empty foot hangs over the plate.
                .frame(width: pieceWidth, height: (pieceHeight * GateRosterMetrics.baseLine).rounded(), alignment: .top)
            plate
        }
        .frame(width: width)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func figure(height: CGFloat) -> some View {
        let art = Image(decorative: piece)
            .resizable()
            .frame(width: isForge ? height * GateRosterMetrics.hoodedAspect : pieceWidth, height: height)
            .frame(width: pieceWidth, height: height)
        if isForge {
            // Nobody yet: the hooded piece, a grey ghost in the dark, the painted plus on its chest.
            let plus = pieceWidth * 0.36
            art
                .saturation(0)
                .opacity(isChosen ? DarkFantasyTheme.opacityDense : DarkFantasyTheme.opacityStrong)
                .overlay(alignment: .top) {
                    Image(decorative: "slot-plus")
                        .resizable()
                        .frame(width: plus, height: plus)
                        .shadow(color: DarkFantasyTheme.glowEmber.opacity(DarkFantasyTheme.opacityHeavy), radius: 5)
                        .padding(.top, height * 0.42 - plus / 2)
                }
                .dualShadow(
                    glowColor: isChosen ? DarkFantasyTheme.glowEmber.opacity(DarkFantasyTheme.opacityHeavy) : .clear,
                    glowRadius: 10,
                    depth: .panel
                )
        } else if isChosen {
            // His torch lights him; the others wait in the shade.
            art.dualShadow(
                glowColor: DarkFantasyTheme.glowWarm.opacity(DarkFantasyTheme.opacityStrong),
                glowRadius: 10,
                depth: .panel
            )
        } else {
            art
                .saturation(0.9)
                .opacity(DarkFantasyTheme.opacityOpaque)
        }
    }

    private var plate: some View {
        Text(caption)
            .font(DarkFantasyTheme.gatePieceName)
            .foregroundStyle(family.ink)
            .opacity(isForge && !isChosen ? DarkFantasyTheme.opacityDense : 1)
            .shadow(color: family.inkShadow, radius: 0, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.leading, GateRosterSlot.plateInset)
            // The stud sits on the plate's right corner: the name keeps clear of it.
            .padding(.trailing, GateRosterSlot.plateInset + (level == nil ? 0 : GateRosterSlot.studRoom))
            .frame(width: max(1, width - 2), height: GateRosterMetrics.plateHeight)
            .background(ForgedPlate(family: family))
            .overlay(alignment: .topTrailing) {
                if let level {
                    GateLevelStud(level: level)
                        .offset(x: GateRosterMetrics.gap, y: -GateLevelStud.size / 2)
                }
            }
    }

    private static let plateInset: CGFloat = 7
    private static let studRoom: CGFloat = 10
}

/// A level on the kit's red stud, the way a tab carries its count.
private struct GateLevelStud: View {
    let level: Int

    static let size: CGFloat = 24

    var body: some View {
        Text("\(level)")
            .font(DarkFantasyTheme.badge)
            .foregroundStyle(DarkFantasyTheme.badgeStudInk)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(DarkFantasyTheme.opacityDense), radius: 0, y: 1)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 5)
            .frame(minWidth: Self.size, minHeight: Self.size)
            .background(Image(decorative: "fk-stud").resizable())
            .depthShadow(.text)
    }
}
