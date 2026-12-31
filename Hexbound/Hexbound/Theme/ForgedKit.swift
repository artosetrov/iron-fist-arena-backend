//
//  ForgedKit.swift
//  Hexbound
//
//  Kit «Плита» (Art, 2026-12-18: "every interface element custom and painted,
//  not only buttons"): the painted pieces the interface is built from. A slab
//  of forged metal with cut corners and rivets — gold for the main action,
//  blued iron for the second, an outline for the quiet one, enamel for what a
//  colour has to say (danger, premium, a fight).
//
//  AI paints, code rules: the sprites carry no text, glow or shadow. Captions,
//  the light of a press, shadows and every animation are drawn here.
//
//  Art and geometry come out of `scripts/ui_kit_assets.py`
//  (`Assets.xcassets/ForgedKit`, `ForgedKitMetrics.swift`) — regenerate, never
//  hand-tune. Prompts and jobs: `docs/08_prompts/UI_KIT_PROMPTS.md`.
//

import SwiftUI

// MARK: - Plates

/// What a plate is made of.
enum ForgedPlateFamily: String, Sendable {
    case gold, iron, smoke, crimson, cobalt, amethyst, ember

    /// Caption colour on this plate.
    var ink: Color {
        switch self {
        case .gold: return DarkFantasyTheme.textOnGold
        case .iron: return DarkFantasyTheme.forgedInkIron
        case .smoke: return DarkFantasyTheme.forgedInkSmoke
        case .crimson: return DarkFantasyTheme.forgedInkCrimson
        case .cobalt: return DarkFantasyTheme.forgedInkCobalt
        case .amethyst: return DarkFantasyTheme.forgedInkAmethyst
        case .ember: return DarkFantasyTheme.forgedInkEmber
        }
    }

    /// Caption colour on the plate's disabled art.
    var disabledInk: Color {
        self == .smoke ? DarkFantasyTheme.forgedInkSmokeDisabled : DarkFantasyTheme.forgedInkDisabled
    }

    /// The hairline under the letters: a light one on gold (engraved), a dark one on the rest.
    var inkShadow: Color {
        self == .gold ? DarkFantasyTheme.forgedInkEngrave.opacity(0.45) : DarkFantasyTheme.bgAbyss.opacity(0.7)
    }
}

enum ForgedPlateState: Sendable {
    case normal, pressed, disabled
}

/// A painted plate of any width and height: two end caps over a tiled middle.
/// The caps never stretch; the middle repeats, so scratches stay scratches.
struct ForgedPlate: View {
    var family: ForgedPlateFamily = .gold
    var state: ForgedPlateState = .normal

    private var stem: String {
        switch state {
        case .normal: return "fk-plate-\(family.rawValue)"
        case .pressed: return "fk-plate-\(family.rawValue)-pressed"
        // One grey plate for every filled family; the outline keeps its own.
        case .disabled: return family == .smoke ? "fk-plate-smoke-disabled" : "fk-plate-disabled"
        }
    }

    /// The square plate of the same metal, for a button too short for two caps and a middle.
    private var squareName: String? {
        let metal: String
        switch family {
        case .gold: metal = "gold"
        case .iron, .smoke: metal = "iron"
        case .crimson, .cobalt, .amethyst, .ember: return nil
        }
        switch state {
        case .normal: return "fk-icon-\(metal)"
        case .pressed: return "fk-icon-\(metal)-pressed"
        case .disabled: return "fk-icon-\(metal)-disabled"
        }
    }

    var body: some View {
        let name = stem
        let square = squareName
        Canvas { context, size in
            if let square, size.width < size.height * 1.45 {
                context.draw(context.resolve(DuelArt.image(square)), in: CGRect(origin: .zero, size: size))
                return
            }
            ForgedThreePart.draw(
                stem: name,
                cap: ForgedKitMetrics.plateCap,
                solid: ForgedKitMetrics.plateCapSolid,
                tile: ForgedKitMetrics.plateTile,
                in: &context, size: size
            )
        }
        .accessibilityHidden(true)
    }
}

/// Cap · tile · cap, drawn at the view's height. Shared by the plates, the
/// divider's rail and the progress bar's frame.
enum ForgedThreePart {
    /// - Parameters:
    ///   - stem: imageset name without the `-l` / `-m` / `-r` suffix.
    ///   - cap: width of a cap's sprite ÷ height (its inner part is an alpha fade).
    ///   - solid: the solid part of a cap ÷ height — the tile runs between the two.
    ///   - tile: width of one tile ÷ height.
    ///
    /// A fight keeps its plates unpacked; everywhere else `DuelArt` hands out the catalog's own.
    @MainActor
    static func draw(stem: String, cap: CGFloat, solid: CGFloat, tile: CGFloat,
                     in context: inout GraphicsContext, size: CGSize) {
        let width = size.width
        let height = size.height
        guard width > 0, height > 0 else { return }
        let scale = max(1, context.environment.displayScale)
        let pixel = 1 / scale
        let capWidth = (height * cap * scale).rounded() / scale
        let solidWidth = (height * solid * scale).rounded() / scale
        let tileWidth = max(pixel, (height * tile * scale).rounded() / scale)

        let run = width - 2 * solidWidth
        if run > 0 {
            let middle = context.resolve(DuelArt.image("\(stem)-m"))
            var layer = context
            layer.clip(to: Path(CGRect(x: solidWidth, y: 0, width: run, height: height)))
            var x = solidWidth
            while x < width - solidWidth {
                // One device pixel of overlap: two antialiased tile edges side
                // by side would let the background show through as a hairline.
                layer.draw(middle, in: CGRect(x: x, y: 0, width: tileWidth + pixel, height: height))
                x += tileWidth
            }
        }
        context.draw(context.resolve(DuelArt.image("\(stem)-l")), in: CGRect(x: 0, y: 0, width: capWidth, height: height))
        context.draw(context.resolve(DuelArt.image("\(stem)-r")), in: CGRect(x: width - capWidth, y: 0, width: capWidth, height: height))
    }

    /// A strip that repeats along its length, scaled to the rect's height.
    static func tile(_ name: String, aspect: CGFloat, in rect: CGRect, context: inout GraphicsContext) {
        guard rect.width > 0, rect.height > 0 else { return }
        let scale = max(1, context.environment.displayScale)
        let pixel = 1 / scale
        let tileWidth = max(pixel, (rect.height * aspect * scale).rounded() / scale)
        let image = context.resolve(Image(name))
        var layer = context
        layer.clip(to: Path(rect))
        var x = rect.minX
        while x < rect.maxX {
            layer.draw(image, in: CGRect(x: x, y: rect.minY, width: tileWidth + pixel, height: rect.height))
            x += tileWidth
        }
    }
}

// MARK: - Icon plates

/// The square (iron, gold) and round plates an icon sits on.
enum ForgedIconPlateKind: String, Sendable {
    case iron, gold, round
}

struct ForgedIconPlate: View {
    var kind: ForgedIconPlateKind = .iron
    var state: ForgedPlateState = .normal

    private var name: String {
        switch state {
        case .normal: return "fk-icon-\(kind.rawValue)"
        case .pressed: return "fk-icon-\(kind.rawValue)-pressed"
        case .disabled: return "fk-icon-\(kind.rawValue)-disabled"
        }
    }

    var body: some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .accessibilityHidden(true)
    }
}

// MARK: - Panel

/// The painted panel behind a modal or a card: iron frame with cut corners
/// and a gold hairline around a dark face. A 9-slice — the corners keep their
/// size, the rails and the face repeat.
struct ForgedPanel: View {
    /// 22 pt corners instead of 30: for cards under ~120 pt.
    var small: Bool = false

    var body: some View {
        let corner = small ? ForgedKitMetrics.panelCornerSmall : ForgedKitMetrics.panelCorner
        // Its rails repeat, so it is painted like a canvas: a fight keeps it unpacked.
        DuelArt.image(small ? "fk-panel-sm" : "fk-panel")
            .resizable(
                capInsets: EdgeInsets(top: corner, leading: corner, bottom: corner, trailing: corner),
                resizingMode: .tile
            )
            .frame(minWidth: corner * 2 + 1, minHeight: corner * 2 + 1)
            .accessibilityHidden(true)
    }
}

extension View {
    /// The painted panel as this view's background, with the dual shadow a
    /// floating surface carries (accent glow + depth).
    func forgedPanel(small: Bool = false, glow: Color = .clear) -> some View {
        background(
            ForgedPanel(small: small)
                .shadow(color: glow, radius: 24)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: small ? 8 : 24, y: small ? 3 : 8)
        )
    }
}

// MARK: - Tag

/// A word on the iron count tab (`slot-tab-count`), with a painted icon before
/// it if there is one: status lines (REQUEST SENT, 3 – 1, TODAY). Kit v2
/// (2026-12-19): tags replace the tinted capsules. The tab's ends keep their
/// shape, the middle stretches with the word.
struct ForgedTag: View {
    let text: String
    var icon: String? = nil
    var ink: Color = DarkFantasyTheme.textSecondary
    var height: CGFloat = 26
    /// For art with air of its own round it (the hourglass): a bigger square, the same tag.
    var iconSide: CGFloat = 18
    /// A gem set before the word, in this colour (a look's rarity).
    var dot: Color? = nil
    /// The tag may be no wider than this: a name that can be long shrinks, then is cut,
    /// where it would run off its place. Nil: as wide as its word.
    var widest: CGFloat? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let dot {
                Circle()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.forgedGlowCore, dot, dot.opacity(0.75)],
                        center: UnitPoint(x: 0.35, y: 0.3),
                        startRadius: 0,
                        endRadius: 6
                    ))
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
                    .shadow(color: dot.opacity(0.8), radius: 3)
            }
            if let icon {
                Image(decorative: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: iconSide, height: iconSide)
                    // A sign (`mark-…`) takes the word's ink; a picture keeps its own colours.
                    .foregroundStyle(ink)
            }
            Text(text)
                .font(DarkFantasyTheme.itemSlotTab)
                .tracking(1)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
        }
        .padding(.horizontal, 12)
        .frame(height: height)
        .background {
            Image(decorative: "slot-tab-count")
                .resizable(capInsets: EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10), resizingMode: .stretch)
                .interpolation(.high)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 1.5, y: 1)
        }
        .fixedSize(horizontal: widest == nil, vertical: true)
        .frame(maxWidth: widest)
    }
}

// MARK: - Who stands behind a hero

/// Whose eye it is and what it does. Nil when the server did not say, for monsters
/// and for the player himself.
enum RivalEye {
    /// A bot: drowned in blue blood, He Who Remembers plays for him.
    case drowned
    /// A living player, in the game now.
    case open
    /// A living player who is away: his hero fights, he sleeps.
    case shut

    init?(isBot: Bool?, isOnline: Bool?) {
        guard let isBot else { return nil }
        // A server that does not know who is here leaves the eye open.
        self = isBot ? .drowned : isOnline == false ? .shut : .open
    }

    /// The page of all three in the Book (`book-full.json` on the site): it opens
    /// with "if there is no white left in the eye".
    static let page = "the-drowned-eye"

    var asset: String {
        switch self {
        case .drowned: "icon-bot-eye"
        case .open: "icon-living-eye"
        case .shut: "icon-shut-eye"
        }
    }

    var meaning: String {
        switch self {
        case .drowned: tr("The blood does the fighting. Not a living player.", "Дерётся кровь. Не живой игрок.")
        case .open: tr("There is white in the eye. A living player, here now.", "В глазу виден белок. Живой игрок, сейчас здесь.")
        case .shut: tr("The eye is shut. A living player, away for now.", "Глаз закрыт. Живой игрок, сейчас не в игре.")
        }
    }

    var spokenName: String {
        switch self {
        case .drowned: tr("Bot", "Бот")
        case .open: tr("Living player, online", "Живой игрок, в игре")
        case .shut: tr("Living player, offline", "Живой игрок, не в игре")
        }
    }

    /// For VoiceOver, after the name.
    static func spoken(_ eye: RivalEye?) -> String {
        eye.map { ", \($0.spokenName)" } ?? ""
    }
}

/// The eye over a rival (Art, 2026-12-29; it replaced the words BOT and PLAYER).
/// The sign is not self-evident: `meaning` stands beside it on the profile and in
/// the arena's STATS.
struct RivalEyeIcon: View {
    let eye: RivalEye?
    var size: CGFloat = 30

    var body: some View {
        if let eye {
            Image(decorative: eye.asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 2, y: 1)
        }
    }
}

extension AppState {
    /// The Book opens at the page of the eye (`MainRouterView` shows it).
    func openEyePage() {
        HapticManager.light()
        bookPage = LoreLink(id: RivalEye.page)
    }
}

/// The eye under the finger: opens its page in the Book (Art, 2026-12-29).
struct RivalEyeButton: View {
    let eye: RivalEye?
    var size: CGFloat = 30

    @Environment(AppState.self) private var appState

    var body: some View {
        if let eye {
            let reach = max(size, LayoutConstants.touchMin)
            Button { appState.openEyePage() } label: {
                RivalEyeIcon(eye: eye, size: size)
                    .frame(width: reach, height: reach)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // The finger's room is wider than the eye; the layout knows only the eye.
            .padding(-(reach - size) / 2)
            .accessibilityLabel("\(eye.spokenName). What the eye means")
        }
    }
}

/// The eye with what it means, in words. The whole line opens the Book.
struct RivalEyeNote: View {
    let eye: RivalEye
    var size: CGFloat = 30

    @Environment(AppState.self) private var appState

    var body: some View {
        Button { appState.openEyePage() } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                RivalEyeIcon(eye: eye, size: size)
                Text(eye.meaning)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                GameGlyph("chevron.right")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            .frame(minHeight: LayoutConstants.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(eye.spokenName). \(eye.meaning)")
        .accessibilityHint("Opens the Book")
    }
}

/// Where the eye stands inside a row that is itself a button.
private struct RivalEyeSpot: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

private struct RivalEyeOverRow: ViewModifier {
    let hasEye: Bool
    let reach: CGFloat
    @Environment(AppState.self) private var appState

    func body(content: Content) -> some View {
        content
            .accessibilityActions {
                if hasEye { Button(tr("What the eye means", "Что значит глаз")) { appState.openEyePage() } }
            }
            .overlayPreferenceValue(RivalEyeSpot.self) { spot in
                GeometryReader { geo in
                    if hasEye, let spot {
                        let eye = geo[spot]
                        Button { appState.openEyePage() } label: {
                            Color.clear
                                .frame(width: reach, height: reach)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: eye.midX, y: eye.midY)
                        .accessibilityHidden(true)
                    }
                }
            }
    }
}

extension View {
    /// A player who is away stands grey, so who is here is seen at a glance (Art,
    /// 2026-12-29). Not in the duel: there grey is the dead.
    func greyWhenAway(_ eye: RivalEye?) -> some View {
        grayscale(eye == .shut ? 1 : 0)
    }

    /// Marks the eye for `opensEyePage`.
    func eyeSpot() -> some View {
        anchorPreference(key: RivalEyeSpot.self, value: .bounds) { $0 }
    }

    /// On a button with an eye in its label: a button inside a button's label is not
    /// heard, so the eye's own touch lies over the row, where `eyeSpot` says.
    func opensEyePage(_ eye: RivalEye?, reach: CGFloat = LayoutConstants.touchMin) -> some View {
        modifier(RivalEyeOverRow(hasEye: eye != nil, reach: reach))
    }
}

// MARK: - Lettering on a plate

extension View {
    /// One line of lettering that takes up only its ink: from the top of a
    /// capital down to the baseline. `capHeight` is the type size times the
    /// face's cap height (`DarkFantasyTheme.displayCapHeight` for Pirata,
    /// `numeralCapHeight` for Oswald).
    ///
    /// For words on a painted piece of a fixed height. A line box is a quarter
    /// to a half taller than its letters, so two boxes do not fit where two
    /// lines of ink do, and a stack of them never sits in the middle of the
    /// face. Lines set this way are spaced by what the eye sees, and their
    /// height is known before they are drawn:
    /// `scripts/check_plate_lettering.py` adds it up against the plate's face.
    func inkLine(_ capHeight: CGFloat) -> some View {
        lineLimit(1)
            // Its own height whatever it is offered: a text with a scale
            // factor would shrink to fit the cap height.
            .fixedSize(horizontal: false, vertical: true)
            .alignmentGuide(VerticalAlignment.bottom) { $0[VerticalAlignment.lastTextBaseline] }
            .frame(height: capHeight, alignment: .bottom)
    }
}

/// A kit button's label of two lines: what it does, and what that costs
/// ("Rematch" / "Free, once a day"). The plate is made for one line; as two
/// line boxes the lower one stood on its rim (Art, 2026-12-28). Both are set by
/// their ink, so the pair stands in the middle of the plate's face.
struct PlateTwoLines: View {
    let title: String
    let caption: String

    var body: some View {
        VStack(spacing: 7) {
            Text(title)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .inkLine(DarkFantasyTheme.buttonLabelCompactSize * DarkFantasyTheme.displayCapHeight)
            Text(caption)
                .font(DarkFantasyTheme.uiLabel)
                .tracking(0)
                .opacity(0.8)
                .inkLine(14 * DarkFantasyTheme.bodyCapHeight)
        }
    }
}

// MARK: - Divider

/// A forged rail with a gold boss at its middle.
struct ForgedDivider: View {
    var showsBoss: Bool = true
    var railHeight: CGFloat = 8

    var body: some View {
        let bossHeight = railHeight * ForgedKitMetrics.dividerBossHeight
        Canvas { context, size in
            let rail = CGSize(width: size.width, height: railHeight)
            var layer = context
            layer.translateBy(x: 0, y: (size.height - railHeight) / 2)
            ForgedThreePart.draw(
                stem: "fk-divider",
                cap: ForgedKitMetrics.dividerCap,
                solid: ForgedKitMetrics.dividerCapSolid,
                tile: ForgedKitMetrics.dividerTile,
                in: &layer, size: rail
            )
            if showsBoss {
                let width = railHeight * ForgedKitMetrics.dividerBossWidth
                context.draw(
                    context.resolve(Image("fk-divider-boss")),
                    in: CGRect(x: (size.width - width) / 2, y: (size.height - bossHeight) / 2, width: width, height: bossHeight)
                )
            }
        }
        .frame(height: showsBoss ? bossHeight : railHeight)
        .frame(minWidth: railHeight * ForgedKitMetrics.dividerCapSolid * 2)
        .accessibilityHidden(true)
    }
}

// MARK: - Progress bar

/// A painted progress bar: bed, fill, forged frame on top. The fill is
/// uncovered up to its fraction, never stretched, and the uncovering animates
/// with whatever animates `fraction`.
struct ForgedProgressBar: View {
    /// 0…1; clamped.
    var fraction: Double
    var height: CGFloat = 24
    /// nil = the painted gold fill. A colour = the grey fill tinted with it
    /// (stamina, a tier's metal).
    var tint: Color? = nil
    /// A tug of war: the rest of the window is filled too, in this colour (the
    /// other side's share), instead of showing the bed.
    var restTint: Color? = nil
    /// The part of `fraction` that is the value's own (the rest came from
    /// gear): drawn dimmer, so the two read apart on one bar (the hero's stat
    /// plates, 2026-12-19). Clamped to `fraction`.
    var base: Double? = nil

    var body: some View {
        let clamped = CGFloat(max(0, min(1, fraction)))
        let fillName = tint == nil ? "fk-bar-fill" : "fk-bar-fill-neutral"
        ZStack {
            Canvas { context, size in
                ForgedThreePart.tile("fk-bar-bed", aspect: 6, in: Self.window(in: size), context: &context)
            }
            if let restTint {
                Canvas { context, size in
                    ForgedThreePart.tile("fk-bar-fill-neutral", aspect: 6, in: Self.window(in: size), context: &context)
                }
                .colorMultiply(restTint)
            }
            Canvas { context, size in
                ForgedThreePart.tile(fillName, aspect: 6, in: Self.window(in: size), context: &context)
            }
            .colorMultiply(tint ?? .white)
            .mask(alignment: .leading) {
                GeometryReader { geo in
                    let window = Self.window(in: geo.size)
                    Rectangle()
                        .frame(width: window.minX + window.width * clamped)
                }
            }
            if let base {
                let own = min(clamped, CGFloat(max(0, base)))
                Canvas { context, size in
                    let window = Self.window(in: size)
                    let rect = CGRect(x: window.minX, y: window.minY, width: window.width * own, height: window.height)
                    context.fill(Path(rect), with: .color(DarkFantasyTheme.bgAbyss.opacity(0.38)))
                }
            }
            Canvas { context, size in
                ForgedThreePart.draw(
                    stem: "fk-bar-frame",
                    cap: ForgedKitMetrics.barCap,
                    solid: ForgedKitMetrics.barCapSolid,
                    tile: ForgedKitMetrics.barTile,
                    in: &context, size: size
                )
            }
        }
        .frame(height: height)
        .frame(minWidth: height * ForgedKitMetrics.barCapSolid * 2)
        .accessibilityHidden(true)
    }

    /// The frame's window, two points wider than its opening so no bed shows
    /// as a light line under the rails.
    private static func window(in size: CGSize) -> CGRect {
        let h = size.height
        let left = h * ForgedKitMetrics.barHollowLeading - 2
        let right = h * ForgedKitMetrics.barHollowTrailing - 2
        let top = h * ForgedKitMetrics.barRimTop - 2
        let bottom = h * ForgedKitMetrics.barRimBottom - 2
        return CGRect(x: left, y: top, width: max(0, size.width - left - right), height: max(0, h - top - bottom))
    }
}

// MARK: - Switch

/// A forged switch: a painted track (dark when off, lit gold when on) with
/// the round iron stud as its knob.
struct ForgedToggleStyle: ToggleStyle {
    var height: CGFloat = 32

    func makeBody(configuration: Configuration) -> some View {
        ForgedSwitchRow(configuration: configuration, height: height)
    }
}

private struct ForgedSwitchRow: View {
    @Environment(\.isEnabled) private var isEnabled

    let configuration: ToggleStyleConfiguration
    let height: CGFloat

    var body: some View {
        let isOn = configuration.isOn
        let width = height * ForgedKitMetrics.switchAspect
        let knob = height * 0.86
        HStack(spacing: LayoutConstants.spaceMS) {
            configuration.label
            Spacer(minLength: LayoutConstants.spaceSM)
            Button {
                SFXManager.shared.play(.uiToggle)
                configuration.isOn.toggle()
            } label: {
                Image(isOn ? "fk-switch-on" : "fk-switch-off")
                    .resizable()
                    .frame(width: width, height: height)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        ForgedIconPlate(kind: .round)
                            .frame(width: knob, height: knob)
                            .padding(.horizontal, height * 0.1)
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2, y: 1)
                    }
                    .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
                    .animation(.easeOut(duration: MotionConstants.fast), value: isOn)
            }
            .buttonStyle(.plain)
            .opacity(isEnabled ? 1 : 0.45)
            .accessibilityHidden(true)   // the row speaks for the switch
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(Text(isOn ? "On" : "Off"))
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

extension ToggleStyle where Self == ForgedToggleStyle {
    static var forged: ForgedToggleStyle { ForgedToggleStyle() }
}

// MARK: - Forged well

/// A block inside a card — rewards, losses, a loot row, a counter pill.
/// The small iron panel (cut corners, gold hairline) with the face sunk a
/// shade and, when the block means something, washed in its colour from
/// below. It replaces the flat rounded rectangle with a 1 pt stroke that
/// read as a web form (Art, 2026-12-21: "слишком шаблонно").
struct ForgedWellModifier: ViewModifier {
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    ForgedPanel(small: true)
                    if let tint {
                        LinearGradient(
                            colors: [tint.opacity(0.0), tint.opacity(0.16)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .padding(ForgedKitMetrics.panelCornerSmall * 0.32)
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                    }
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 6, y: 2)
            }
    }
}

extension View {
    func forgedWell(tint: Color? = nil) -> some View {
        modifier(ForgedWellModifier(tint: tint))
    }
}


// MARK: - Shade behind a card

extension View {
    /// A pool of shadow behind a hero card instead of a coloured halo: the busy
    /// painted backdrop falls dark around the card and the card stands out
    /// (Art, 2026-12-21: "должно быть затемнение, чтобы карточка выделялась").
    func cardShade(_ isOn: Bool = true, spread: CGFloat = 40) -> some View {
        background {
            if isOn {
                RoundedRectangle(cornerRadius: spread)
                    .fill(DarkFantasyTheme.bgAbyss.opacity(0.82))
                    .padding(-spread)
                    .blur(radius: spread * 0.8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
