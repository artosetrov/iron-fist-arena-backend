//
//  DiceTabView.swift
//  Hexbound
//
//  Hero → DICE (DICE_RUNES_DESIGN.md §5). Each die: six faces in a 3×2 grid,
//  a rune sits in the corner of its face; open sockets show as rings, closed
//  ones as a lock with the level that opens them. Tap a face → rune picker.
//  Runes are unlocked in TALENTS; socketing is free and instant out of combat.
//

import SwiftUI

struct DiceTabView: View {
    @Environment(AppState.self) private var appState
    /// Its rune picker is not here but on the screen's root: `RunePickerHost`.
    @Bindable var vm: DiceTabViewModel
    /// Jump to the TALENTS tab (to unlock a rune).
    var onOpenTalents: () -> Void = {}
    @State private var bookLink: LoreLink?

    var body: some View {
        VStack(spacing: LayoutConstants.sectionGap) {
            if let data = vm.data {
                rules
                diePanel(.attack, data: data).id(Self.panelID(.attack))
                diePanel(.guardDie, data: data).id(Self.panelID(.guardDie))
            } else if vm.isLoading {
                HexPulseLoader(.compact)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if let err = vm.errorMessage {
                ErrorStateView.loadFailed(message: err) { Task { await vm.load() } }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        // Not while the runes lie open over it.
        .guideAnchor(vm.data == nil || vm.picking != nil ? nil : GuideAnchorID.diceScreen)
        .task { await vm.load() }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id, openingRule: LoreHowTo.runesStep).environment(appState)
        }
    }

    /// The first rune's lesson scrolls to its die.
    static func panelID(_ kind: DiceKind) -> String { "dice-panel-\(kind.profileKey)" }

    // MARK: - How it works

    /// The rules live in the Library, with pictures (Art, 2026-12-28): the page opens at the
    /// runes. Three steps of text used to push the dice themselves off the screen.
    private var rules: some View {
        WorldBookLink(volume: Self.cityVolume, title: tr("How Dice Work", "Как работают кости")) {
            SFXManager.shared.play(.scrollUnfurl)
            HapticManager.light()
            bookLink = LoreLink(id: "arena")
        }
        .accessibilityHint("Opens the Library at the rules of the dice")
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The Arena's page stands in the City volume: its ribbon.
    private static let cityVolume = 2

    // MARK: - Die panel

    private func dieColor(_ kind: DiceKind) -> Color { kind == .attack ? DarkFantasyTheme.danger : DarkFantasyTheme.info }

    private func diePanel(_ kind: DiceKind, data: DiceLoadoutResponse) -> some View {
        let die = data.loadout(kind)
        let columns = Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM), count: 3)
        let color = dieColor(kind)
        let freeSocket = die.used < die.sockets
        // Nothing left to set: the way on is the Talents, not another tap on a face.
        let needsRune = freeSocket && vm.idleRunes(kind) == 0
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            // Header: the die itself, what it does, its sockets as gems.
            HStack(spacing: LayoutConstants.spaceMS) {
                Image(kind == .attack ? "dice-showcase-attack" : "dice-showcase-guard")
                    .resizable().scaledToFit()
                    .frame(width: 52, height: 52)
                    .shadow(color: color.opacity(0.45), radius: 8)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(kind == .attack ? tr("Attack Die", "Кость атаки") : tr("Guard Die", "Кость защиты"))
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(color)
                    Text(kind == .attack ? tr("Where you strike", "Куда бьёшь") : tr("What you cover", "Что закрываешь"))
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                Spacer(minLength: 0)
                socketGems(die, color: color)
            }

            ForgedDivider(showsBoss: false, railHeight: 5).frame(height: 8)

            LazyVGrid(columns: columns, spacing: LayoutConstants.spaceMS) {
                ForEach(0..<6, id: \.self) { face in
                    faceCell(kind, face: face, data: data)
                }
            }

            // What to do next, in words.
            Button(action: onOpenTalents) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(die.sockets == 0 ? "rune-socket-locked" : "rune-socket-empty")
                        .resizable().scaledToFit()
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                    Text(nextStep(die, needsRune: needsRune))
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(freeSocket ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if needsRune {
                        GameGlyph("chevron.right")
                            .font(DarkFantasyTheme.caption.bold())
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(needsRune)
            .accessibilityRemoveTraits(needsRune ? [] : .isButton)

            if die.used > 0 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(tr("Runes fire", "Руны срабатывают"))
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                    ForgedProgressBar(fraction: die.landChance, height: 18, tint: color)
                    Text("\(Int((die.landChance * 100).rounded()))%")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Runes fire in \(Int((die.landChance * 100).rounded())) percent of rounds")
            }
        }
        .padding(LayoutConstants.spaceMD)
        .forgedWell(tint: color)
    }

    private func nextStep(_ die: DiceDieLoadout, needsRune: Bool) -> String {
        if die.sockets == 0 {
            return tr("The first rune socket opens at Lv. \(die.nextSocketLevel ?? 2).", "Первое гнездо для руны откроется на ур. \(die.nextSocketLevel ?? 2).")
        }
        if die.used < die.sockets {
            return needsRune ? tr("A socket is free. Learn a rune for it in Talents.", "Гнездо свободно. Выучи для него руну в Талантах.") : tr("A socket is free. Tap any face to set a rune.", "Гнездо свободно. Нажми на любую грань и поставь руну.")
        }
        if let next = die.nextSocketLevel {
            return tr("All sockets used. Another opens at Lv. \(next).", "Все гнёзда заняты. Ещё одно откроется на ур. \(next).")
        }
        return tr("All sockets used. Tap a face to swap its rune.", "Все гнёзда заняты. Нажми на грань, чтобы сменить руну.")
    }

    /// One gem per socket the die can ever have: set (a rune), open, or still locked.
    private func socketGems(_ die: DiceDieLoadout, color: Color) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<max(die.maxSockets, die.sockets), id: \.self) { i in
                Group {
                    if i < die.used {
                        Circle()
                            .fill(RadialGradient(colors: [DarkFantasyTheme.forgedGlowCore, color, color.opacity(0.7)],
                                                 center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 9))
                            .overlay(Circle().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
                            .shadow(color: color.opacity(0.8), radius: 4)
                            .padding(3)
                    } else {
                        Image(i < die.sockets ? "rune-socket-empty" : "rune-socket-locked")
                            .resizable().scaledToFit()
                            .opacity(i < die.sockets ? 1 : 0.45)
                    }
                }
                .frame(width: 22, height: 22)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(die.used) of \(die.sockets) rune sockets used")
    }

    private static let dieSide: CGFloat = 84

    fileprivate static func light(of asset: String?) -> Color {
        DiceRuneSign(asset: asset).map { Color(uiColor: $0.power.color) } ?? .clear
    }

    private func faceCell(_ kind: DiceKind, face: Int, data: DiceLoadoutResponse) -> some View {
        let die = data.loadout(kind)
        let key = vm.runeKey(kind, face: face)
        let rune = data.rune(key)
        // Only a wait with nothing to show for it dims the face: a rune shown early is set.
        let isShownEarly = vm.pending?.isOn(kind, face) ?? false
        let saving = !isShownEarly && vm.savingFace?.kind == kind && vm.savingFace?.face == face
        let falling = vm.falling.flatMap { $0.isOn(kind, face) ? $0 : nil }
        let landed = vm.landed.flatMap { $0.isOn(kind, face) ? $0 : nil }
        let canAddMore = die.used < die.sockets
        return Button { vm.tapFace(kind, face: face) } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                ZStack(alignment: .bottomTrailing) {
                    DiceDieView(kind: kind, face: face, runeAsset: falling == nil ? rune?.asset : nil, size: Self.dieSide,
                                look: .standard(appState.currentCharacter?.characterClass ?? .warrior))
                        // A face with a rune in it stays lit in the rune's colour, a bare one does not.
                        .shadow(color: falling == nil ? Self.light(of: rune?.asset).opacity(0.7) : .clear, radius: 9)
                    if rune == nil, canAddMore {
                        // An open socket calls for a rune: it breathes.
                        DiceFaceSocketHint()
                            .padding(2)
                    }
                    if let falling { DiceRuneFall(asset: falling.rune.asset, die: Self.dieSide).id(falling.id) }
                    if let landed { DiceRuneStrike(asset: landed.rune.asset, die: Self.dieSide).id(landed.id) }
                }
                .opacity(saving ? 0.5 : 1)
                if let rune {
                    Text(rune.name.tr)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    ForgedTag(text: DiceZone.of(face: face).label.capitalized, height: 24)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .guideAnchor(GuideManager.shared.runeTarget?.isOn(kind, face) == true ? GuideAnchorID.diceFace : nil)
        .accessibilityLabel(Text("\(kind.title), \(DiceZone.of(face: face).label) face\(rune.map { ", rune \($0.name)" } ?? ", empty")"))
        .accessibilityHint(Text("Choose a rune for this face"))
    }
}

/// The open socket on a bare face while the die has room: the socket ring
/// with a slow golden breath and a "+".
private struct DiceFaceSocketHint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let k = reduceMotion ? 1 : 0.6 + 0.4 * sin(t * 2 * .pi / 1.6)
            Image("rune-socket-empty")
                .resizable().scaledToFit()
                .frame(width: 28, height: 28)
                .overlay {
                    GameGlyph("plus")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                .shadow(color: DarkFantasyTheme.goldBright.opacity(0.9 * k), radius: 6 * k)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A rune set on its face

/// The stone comes down into the corner it will sit in (`DiceDieView` draws it there afterwards).
private struct DiceRuneFall: View {
    let asset: String
    let die: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDown = false

    var body: some View {
        Image(decorative: asset)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: die * DiceRuneSign.stoneShare, height: die * DiceRuneSign.stoneShare, alignment: .bottomTrailing)
            .shadow(color: DiceTabView.light(of: asset), radius: 8)
            .padding(die * 0.01)
            .offset(y: isDown || reduceMotion ? 0 : -die * 0.9)
            .opacity(isDown || reduceMotion ? 1 : 0.2)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeIn(duration: DiceTabViewModel.fallSeconds)) { isDown = true }
            }
    }
}

/// It strikes: a ring and sparks off the corner, gone in under a second.
private struct DiceRuneStrike: View {
    let asset: String
    let die: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSpent = false

    var body: some View {
        ZStack {
            Image(decorative: "fx-ring")
                .resizable()
                .scaledToFit()
                .frame(width: die * 1.1, height: die * 1.1)
                .scaleEffect(isSpent || reduceMotion ? 1 : 0.3)
            Image(decorative: "fx-sparks")
                .resizable()
                .scaledToFit()
                .frame(width: die * 0.95, height: die * 0.95)
                .scaleEffect(isSpent || reduceMotion ? 1 : 0.5)
        }
        .shadow(color: DiceTabView.light(of: asset), radius: 6)
        .opacity(isSpent ? 0 : 1)
        // Round the stone's own middle, in the die's lower right corner.
        .frame(width: die * DiceRuneSign.stoneShare, height: die * DiceRuneSign.stoneShare)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: MotionConstants.reward)) { isSpent = true }
        }
    }
}

// MARK: - Rune picker

/// The picker over the whole screen (Art, 2026-12-29: "why not open it higher, so all the
/// runes fit without a scroll?"). Inside the tab it lay under the header and was cut by the
/// scroll view it stood in.
struct RunePickerHost: View {
    @Bindable var vm: DiceTabViewModel
    /// Jump to the TALENTS tab (to unlock a rune).
    var onOpenTalents: () -> Void = {}

    var body: some View {
        ZStack {
            if let pick = vm.picking, let data = vm.data {
                RunePickerOverlay(vm: vm, data: data, kind: pick.kind, face: pick.face, onOpenTalents: {
                    vm.picking = nil
                    onOpenTalents()
                })
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: vm.picking?.face)
    }
}

private struct RunePickerOverlay: View {
    @Bindable var vm: DiceTabViewModel
    let data: DiceLoadoutResponse
    let kind: DiceKind
    let face: Int
    let onOpenTalents: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            DarkFantasyTheme.bgAbyss.opacity(0.6)
                .ignoresSafeArea()
                .onTapGesture { vm.picking = nil }

            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                HStack(alignment: .firstTextBaseline) {
                    Text(kind == .attack ? tr("Attack Runes", "Руны атаки") : tr("Guard Runes", "Руны защиты"))
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Text(tr("\(DiceZone.of(face: face).label) face", "Грань: \(DiceZone.of(face: face).label)"))
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                    Button { vm.picking = nil } label: { GameGlyph("xmark") }
                        .buttonStyle(.closeButton)
                        .accessibilityLabel("Close")
                }

                if data.loadout(kind).sockets == 0 {
                    Text(tr("No socket on this die yet. The first opens at Lv. \(data.loadout(kind).nextSocketLevel ?? 2).", "На этой кости пока нет гнёзд. Первое откроется на ур. \(data.loadout(kind).nextSocketLevel ?? 2)."))
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }

                // As tall as its runes, five at most: it scrolls only where the phone is too short.
                ViewThatFits(in: .vertical) {
                    runeList
                    ScrollView { runeList }
                }
            }
            .padding(LayoutConstants.spaceLG)
            .forgedPanel()
            .padding(.horizontal, LayoutConstants.spaceSM)
            .padding(.top, LayoutConstants.spaceMD)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { vm.picking = nil }
    }

    private var runeList: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if let current = data.rune(vm.runeKey(kind, face: face)) {
                Button { vm.socket(nil, kind: kind, face: face) } label: {
                    row(current, trailing: tr("Take Off", "Снять"), trailingColor: DarkFantasyTheme.danger, dim: false)
                }
                .buttonStyle(.plain)
            }
            ForEach(vm.shelf(for: kind).filter { $0.key != vm.runeKey(kind, face: face) }) { rune in
                if rune.owned {
                    Button { vm.socket(rune, kind: kind, face: face) } label: {
                        row(rune, trailing: rune.socketed.map { tr("Move from \(DiceZone.of(face: $0.face).label.capitalized)", "Перенести с грани: \(DiceZone.of(face: $0.face).label.capitalized)") } ?? tr("Set", "Поставить"),
                            trailingColor: DarkFantasyTheme.goldBright, dim: false)
                    }
                    .buttonStyle(.plain)
                    .guideAnchor(GuideManager.shared.runeTarget?.rune == rune.key ? GuideAnchorID.diceRune : nil)
                } else {
                    Button(action: onOpenTalents) {
                        row(rune, trailing: tr("Unlock", "Открыть"), trailingColor: DarkFantasyTheme.textTertiary, dim: true,
                            footnote: tr("Talents · \(rune.nodeName ?? rune.name) · \(rune.nodeCost ?? 1) SP", "Таланты · \(rune.nodeName ?? rune.name) · \(rune.nodeCost ?? 1) оч."))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ rune: DiceRuneEntry, trailing: String, trailingColor: Color, dim: Bool, footnote: String? = nil) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Image(rune.asset)
                .resizable().scaledToFit()
                .frame(width: 44, height: 50)
                .saturation(dim ? 0 : 1)
                .opacity(dim ? 0.5 : 1)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(rune.name.tr)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(dim ? DarkFantasyTheme.textTertiary : DarkFantasyTheme.textPrimary)
                    Text(rune.tierLabel)
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(rune.tier == "great" ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textTertiary)
                }
                Text(rune.desc.tr)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let footnote {
                    Text(footnote)
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
            }
            Spacer(minLength: LayoutConstants.spaceXS)
            Text(trailing)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(trailingColor)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        // Its last line stood on the well's rim at 8 pt (Art, 2026-12-28).
        .padding(.vertical, LayoutConstants.spaceMS)
        .frame(minHeight: 56)
        .forgedWell(tint: dim ? nil : DarkFantasyTheme.gold)
    }
}
