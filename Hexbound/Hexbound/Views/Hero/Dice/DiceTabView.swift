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
    @Bindable var vm: DiceTabViewModel
    /// Jump to the TALENTS tab (to unlock a rune).
    var onOpenTalents: () -> Void = {}

    var body: some View {
        VStack(spacing: LayoutConstants.sectionGap) {
            if let data = vm.data {
                intro(data)
                diePanel(.attack, data: data)
                diePanel(.guardDie, data: data)
            } else if vm.isLoading {
                HexPulseLoader(.compact)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if let err = vm.errorMessage {
                ErrorStateView.loadFailed(message: err) { Task { await vm.load() } }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .task { await vm.load() }
        .overlay {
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

    // MARK: - How it works

    /// Three steps, each with its picture, instead of one paragraph nobody
    /// read (Art, 2026-12-21: "не понятно что это и как этим пользоваться").
    private func intro(_ data: DiceLoadoutResponse) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Text("How Your Dice Work")
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            ForgedDivider(showsBoss: false, railHeight: 5).frame(height: 8)
            howStep(1, image: "dice-showcase-attack",
                    title: "You roll two dice",
                    text: "The attack die picks where you strike; the guard die picks what you cover.")
            howStep(2, image: "rune-socket-empty",
                    title: "Set runes on faces",
                    text: "Tap a face below. When that face lands in a fight, its rune fires.")
            howStep(3, image: "rune-socket-locked",
                    title: "Get runes in Talents",
                    text: "Runes are unlocked in Talents. Setting or moving one is free, any time out of combat.")
        }
        .padding(LayoutConstants.spaceMD)
        .frame(maxWidth: .infinity, alignment: .leading)
        .forgedWell()
    }

    private func howStep(_ n: Int, image: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            Image(image)
                .resizable().scaledToFit()
                .frame(width: 30, height: 30)
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .round))
                .overlay(alignment: .topLeading) {
                    Text("\(n)")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(DarkFantasyTheme.goldBright))
                        .offset(x: -4, y: -4)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                Text(text)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Die panel

    private func dieColor(_ kind: DiceKind) -> Color { kind == .attack ? DarkFantasyTheme.danger : DarkFantasyTheme.info }

    private func diePanel(_ kind: DiceKind, data: DiceLoadoutResponse) -> some View {
        let die = data.loadout(kind)
        let columns = Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM), count: 3)
        let color = dieColor(kind)
        let freeSocket = die.used < die.sockets
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            // Header: the die itself, what it does, its sockets as gems.
            HStack(spacing: LayoutConstants.spaceMS) {
                Image(kind == .attack ? "dice-showcase-attack" : "dice-showcase-guard")
                    .resizable().scaledToFit()
                    .frame(width: 52, height: 52)
                    .shadow(color: color.opacity(0.45), radius: 8)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(kind == .attack ? "Attack Die" : "Guard Die")
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(color)
                    Text(kind == .attack ? "Where you strike" : "What you cover")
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
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(die.sockets == 0 ? "rune-socket-locked" : "rune-socket-empty")
                    .resizable().scaledToFit()
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)
                Text(nextStep(die))
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(freeSocket ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            if die.used > 0 {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text("Runes fire")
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

    private func nextStep(_ die: DiceDieLoadout) -> String {
        if die.sockets == 0 {
            return "The first rune socket opens at Lv. \(die.nextSocketLevel ?? 2)."
        }
        if die.used < die.sockets {
            return "A socket is free — tap any face to set a rune."
        }
        if let next = die.nextSocketLevel {
            return "All sockets used. Another opens at Lv. \(next)."
        }
        return "All sockets used. Tap a face to swap its rune."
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

    private func faceCell(_ kind: DiceKind, face: Int, data: DiceLoadoutResponse) -> some View {
        let die = data.loadout(kind)
        let key = vm.runeKey(kind, face: face)
        let rune = data.rune(key)
        let saving = vm.savingFace?.kind == kind && vm.savingFace?.face == face
        let canAddMore = die.used < die.sockets
        return Button { vm.tapFace(kind, face: face) } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                ZStack(alignment: .bottomTrailing) {
                    DiceDieView(kind: kind, face: face, runeAsset: rune?.asset, size: 84,
                                look: .standard(appState.currentCharacter?.characterClass ?? .warrior))
                    if rune == nil, canAddMore {
                        // An open socket calls for a rune: it breathes.
                        DiceFaceSocketHint()
                            .padding(2)
                    }
                }
                .opacity(saving ? 0.5 : 1)
                if let rune {
                    Text(rune.name)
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
                    Image(systemName: "plus")
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
                .shadow(color: DarkFantasyTheme.goldBright.opacity(0.9 * k), radius: 6 * k)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Rune picker

struct RunePickerOverlay: View {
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
                    Text(kind == .attack ? "Attack Runes" : "Guard Runes")
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Text("\(DiceZone.of(face: face).label) face")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                    Button { vm.picking = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.closeButton)
                        .accessibilityLabel("Close")
                }

                if data.loadout(kind).sockets == 0 {
                    Text("No socket on this die yet — the first opens at Lv. \(data.loadout(kind).nextSocketLevel ?? 2).")
                        .font(DarkFantasyTheme.uiLabel)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }

                ScrollView {
                    VStack(spacing: LayoutConstants.spaceSM) {
                        if let current = data.rune(vm.runeKey(kind, face: face)) {
                            Button { vm.socket(nil, kind: kind, face: face) } label: {
                                row(current, trailing: "Take Off", trailingColor: DarkFantasyTheme.danger, dim: false)
                            }
                            .buttonStyle(.plain)
                        }
                        ForEach(vm.runes(for: kind).filter { $0.key != vm.runeKey(kind, face: face) }) { rune in
                            if rune.owned {
                                Button { vm.socket(rune, kind: kind, face: face) } label: {
                                    row(rune, trailing: rune.socketed.map { "Move from \(DiceZone.of(face: $0.face).label.capitalized)" } ?? "Set",
                                        trailingColor: DarkFantasyTheme.goldBright, dim: false)
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button(action: onOpenTalents) {
                                    row(rune, trailing: "Unlock", trailingColor: DarkFantasyTheme.textTertiary, dim: true,
                                        footnote: "Talents · \(rune.nodeName ?? rune.name) · \(rune.nodeCost ?? 1) SP")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(maxHeight: 420)
            }
            .padding(LayoutConstants.spaceLG)
            .forgedPanel()
            .padding(.horizontal, LayoutConstants.spaceSM)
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
                    Text(rune.name)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(dim ? DarkFantasyTheme.textTertiary : DarkFantasyTheme.textPrimary)
                    Text(rune.tierLabel)
                        .font(DarkFantasyTheme.badge)
                        .foregroundStyle(rune.tier == "great" ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textTertiary)
                }
                Text(rune.desc)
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
        .padding(LayoutConstants.spaceSM)
        .frame(minHeight: 56)
        .padding(.horizontal, LayoutConstants.spaceXS)
        .forgedWell(tint: dim ? nil : DarkFantasyTheme.gold)
    }
}
