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
/// (`Character.plainFigurine`) under the painted plus.
///
/// A plate is never narrower than its name, so every name is whole and of one size.
/// While the pieces fit the phone they share its width as before; a shelf longer than
/// the phone is dragged sideways and brings the chosen piece to the middle (Art, the
/// same day, on five plates squeezed into the screen with names of three sizes: "let
/// it scroll, since the plates are narrow"). Nothing here moves by itself.
struct GateRosterShelf: View {
    let heroes: [Character]
    /// A slot is still free: the hooded piece stands last.
    let showsForge: Bool
    /// The deck's position: a hero's id or `forgeID`.
    let selection: String?
    let forgeID: String
    /// Smaller pieces on a short phone, so the card keeps its room.
    var compact = false
    /// The gate pads the shelf by the screen's margin. A long shelf runs through that
    /// margin to the glass, so a piece leaves at the screen's edge and not before it.
    var margin: CGFloat = LayoutConstants.screenPadding
    let onSelect: (String) -> Void

    var body: some View {
        let metrics = GateRosterMetrics(compact: compact)
        // The first that fits: the whole shelf standing still, or the same shelf to drag.
        ViewThatFits(in: .horizontal) {
            pieces(metrics)
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    pieces(metrics)
                }
                .contentMargins(.horizontal, margin, for: .scrollContent)
                // The chosen piece's light is not cut at the shelf's own height.
                .scrollClipDisabled()
                .padding(.horizontal, -margin)
                .onAppear { bring(selection, with: reader, moving: false) }
                .onChange(of: selection) { _, chosen in bring(chosen, with: reader, moving: true) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: metrics.height)
        .animation(MotionConstants.spring, value: selection)
    }

    /// The chosen piece to the middle of a shelf that does not fit the phone.
    private func bring(_ id: String?, with reader: ScrollViewProxy, moving: Bool) {
        guard let id else { return }
        if moving {
            withAnimation(MotionConstants.spring) { reader.scrollTo(id, anchor: .center) }
        } else {
            reader.scrollTo(id, anchor: .center)
        }
    }

    private func pieces(_ metrics: GateRosterMetrics) -> some View {
        GateShelfRow(gap: GateRosterMetrics.gap, widest: GateRosterMetrics.widestSlot) {
            ForEach(heroes) { hero in
                let chosen = selection == hero.id
                Button { onSelect(hero.id) } label: {
                    GateRosterSlot(
                        piece: hero.figurineAsset,
                        caption: hero.characterName,
                        level: hero.level,
                        isChosen: chosen,
                        isForge: false,
                        metrics: metrics
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(hero.characterName), level \(hero.level)")
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .id(hero.id)
            }
            if showsForge {
                let chosen = selection == forgeID
                Button { onSelect(forgeID) } label: {
                    GateRosterSlot(
                        piece: Character.plainFigurine,
                        caption: tr("New Hero", "Новый герой"),
                        level: nil,
                        isChosen: chosen,
                        isForge: true,
                        metrics: metrics
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Forge a new hero")
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .id(forgeID)
            }
        }
        .padding(.bottom, GateRosterMetrics.shelfFoot)
        .frame(height: metrics.height, alignment: .bottom)
        // The stone runs under every piece and a little past the first and the last.
        .background(alignment: .bottom) {
            Image(decorative: "slot-shelf")
                .resizable(capInsets: EdgeInsets(top: 6, leading: 8, bottom: 4, trailing: 8), resizingMode: .stretch)
                .frame(height: GateRosterMetrics.shelfLip + GateRosterMetrics.plateHeight + GateRosterMetrics.shelfFoot)
                .padding(.horizontal, -GateRosterMetrics.shelfOverhang)
                .depthShadow(.panel)
        }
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

    /// The slot of a short name: five such still fit the narrowest phone. It is the
    /// same whoever is chosen (the bigger piece leans over the gaps), so choosing
    /// moves nobody aside and the shelf keeps its length.
    var narrowestSlot: CGFloat { plainPiece + 10 }
}

// MARK: - The row

/// The pieces side by side, feet on one line. Asked how wide it would like to be, it
/// answers with every slot at its name's width: that is what decides between the
/// standing shelf and the one to drag. Given room, the slots share it evenly, up to
/// `widest` each; a slot never gets less than its name asks.
private struct GateShelfRow: Layout {
    var gap: CGFloat
    var widest: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let slots = widths(in: proposal.width, subviews: subviews)
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: slots.reduce(0, +) + gaps(subviews.count), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let slots = widths(in: bounds.width, subviews: subviews)
        var x = bounds.minX + (bounds.width - slots.reduce(0, +) - gaps(subviews.count)) / 2
        for (subview, width) in zip(subviews, slots) {
            subview.place(
                at: CGPoint(x: x, y: bounds.maxY),
                anchor: .bottomLeading,
                proposal: ProposedViewSize(width: width, height: nil)
            )
            x += width + gap
        }
    }

    private func gaps(_ count: Int) -> CGFloat {
        gap * CGFloat(max(0, count - 1))
    }

    private func widths(in room: CGFloat?, subviews: Subviews) -> [CGFloat] {
        let asked = subviews.map { $0.sizeThatFits(.unspecified).width }
        guard let room, room.isFinite, !asked.isEmpty else { return asked }
        let free = room - gaps(asked.count)
        let share = min(widest, free / CGFloat(asked.count))
        let shared = asked.map { max($0, share) }
        // A long name among short ones would push the even shares past the room.
        return shared.reduce(0, +) <= free + 0.5 ? shared : asked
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
    let metrics: GateRosterMetrics

    private var family: ForgedPlateFamily { isChosen ? .gold : .smoke }
    private var pieceWidth: CGFloat { isChosen ? metrics.chosenPiece : metrics.plainPiece }

    var body: some View {
        let pieceHeight = (pieceWidth * GateRosterMetrics.pieceAspect).rounded()
        VStack(spacing: 0) {
            figure(height: pieceHeight)
                // The frame ends at the base's bottom edge; the canvas's empty foot hangs over the plate.
                // It is as wide as a plain piece: the chosen one leans out of it on both sides.
                .frame(width: metrics.plainPiece, height: (pieceHeight * GateRosterMetrics.baseLine).rounded(), alignment: .top)
            plate
        }
        .frame(minWidth: metrics.narrowestSlot)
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
            // The whole name at its full size: the plate grows, the letters do not shrink.
            .fixedSize(horizontal: true, vertical: false)
            .padding(.leading, GateRosterSlot.plateInset)
            // The stud sits on the plate's right corner: the name keeps clear of it.
            .padding(.trailing, GateRosterSlot.plateInset + (level == nil ? 0 : GateRosterSlot.studRoom))
            // As wide as the slot the row gives it, and never narrower than the name.
            .frame(minWidth: metrics.narrowestSlot - 2, maxWidth: .infinity)
            .frame(height: GateRosterMetrics.plateHeight)
            .background(ForgedPlate(family: family))
            .overlay(alignment: .topTrailing) {
                if let level {
                    GateLevelStud(level: level)
                        .offset(x: GateRosterMetrics.gap, y: -GateLevelStud.size / 2)
                }
            }
            .padding(.horizontal, 1)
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
