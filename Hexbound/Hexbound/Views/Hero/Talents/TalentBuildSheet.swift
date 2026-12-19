//
//  TalentBuildSheet.swift
//  Hexbound
//
//  The two sheets over the talent tree (2026-12-18 redesign):
//    • YOUR BUILD — points per path, what the tree gives in total, the runes it
//      grants and where they sit on the dice, and the reset (free once a week).
//    • HOW TALENTS WORK — the three steps, the node kinds, the node states.
//

import SwiftUI

struct TalentBuildSheet: View {
    let vm: PassiveTreeViewModel
    let layout: TalentTreeLayout
    let diceRunes: [DiceRuneEntry]
    let maxHeight: CGFloat
    let bottomInset: CGFloat
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TalentSheetHeader(title: "YOUR BUILD", subtitle: headline, onClose: onClose)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                    sectionTitle("PATHS")
                    ForEach(layout.lanes) { lane in laneRow(lane) }
                    statSections
                    runeSection
                    resetBlock
                        .padding(.top, LayoutConstants.spaceMS)
                }
                .padding(.horizontal, LayoutConstants.spaceMD + 2)
                .padding(.bottom, max(bottomInset, LayoutConstants.spaceMS) + LayoutConstants.spaceMD)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: maxHeight, alignment: .top)
        .background(TalentPanelBackground())
        .accessibilityAddTraits(.isModal)
    }

    private var headline: String {
        let spent = vm.spentPoints
        let earned = spent + vm.passivePointsAvailable
        return "\(spent) of \(earned) points spent · \(vm.passivePointsAvailable) left"
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.talentCardTag)
            .tracking(1.6)
            .foregroundStyle(DarkFantasyTheme.talentHint)
            .padding(.top, LayoutConstants.spaceMS)
    }

    // MARK: Paths

    private func laneRow(_ lane: TalentLane) -> some View {
        let nodes = lane.nodeIds.compactMap { vm.node($0) }
        let total = nodes.reduce(0) { $0 + $1.rankCostSchedule.reduce(0, +) }
        let spent = nodes.reduce(0) { sum, n in
            let r = vm.committedRank(for: n.id)
            return sum + n.rankCostSchedule.prefix(max(0, r)).reduce(0, +)
        }
        let fraction = total > 0 ? Double(spent) / Double(total) : 0
        return HStack(spacing: LayoutConstants.spaceMS) {
            if let banner = lane.style.banner, UIImage(named: banner) != nil {
                Image(banner)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 28)
                    .accessibilityHidden(true)
            } else {
                Color.clear.frame(width: 22, height: 28)
            }
            Text(lane.style.name)
                .font(DarkFantasyTheme.talentLaneName)
                .tracking(1)
                .foregroundStyle(lane.style.color)
                .frame(width: 112, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(DarkFantasyTheme.talentBlockFill.opacity(0.8))
                    Capsule()
                        .fill(lane.style.color)
                        .frame(width: geo.size.width * max(0, min(1, fraction)))
                }
            }
            .frame(height: 6)
            Text("\(spent) / \(total) SP")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentMuted)
                .monospacedDigit()
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(lane.style.name.capitalized): \(spent) of \(total) skill points")
    }

    // MARK: Totals

    private var statSections: some View {
        let totals = vm.totals(ranks: vm.committedRanks)
        let groups = ["DEFENSE", "OFFENSE", "SUSTAIN", "NO EFFECT IN DICE FIGHTS", "OTHER"]
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            if totals.isEmpty {
                sectionTitle("WHAT IT GIVES")
                Text("Nothing learned yet. Tap a glowing node on the tree.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
            }
            ForEach(groups, id: \.self) { group in
                let rows = totals.filter { $0.stat.group == group }
                if !rows.isEmpty {
                    sectionTitle(group)
                    ForEach(rows) { row in
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.stat.name + (row.stat == .armorPct || row.stat == .resistPct ? " %" : ""))
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(row.stat.isDeadInDice ? DarkFantasyTheme.talentHint : DarkFantasyTheme.talentLabelLit)
                            Spacer()
                            Text(row.stat.format(row.value))
                                .font(DarkFantasyTheme.itemCardValue)
                                .foregroundStyle(row.stat.isDeadInDice ? DarkFantasyTheme.talentHint : DarkFantasyTheme.goldBright)
                        }
                        .padding(.vertical, LayoutConstants.spaceXS)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(DarkFantasyTheme.talentBlockEdge.opacity(0.5)).frame(height: 1)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    // MARK: Runes

    private var runeNodes: [PassiveNode] {
        vm.nodes.filter { $0.rune != nil && vm.committedRank(for: $0.id) > 0 }
    }

    @ViewBuilder
    private var runeSection: some View {
        let runes = runeNodes
        if !runes.isEmpty {
            sectionTitle("RUNES")
            ForEach(runes) { node in
                if let rune = node.rune {
                    let placed = diceRunes.first(where: { $0.nodeKey == node.nodeKey })?.socketed
                    HStack(spacing: LayoutConstants.spaceMS) {
                        if UIImage(named: rune.asset) != nil {
                            Image(rune.asset)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 38)
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(rune.name)
                                .font(DarkFantasyTheme.itemCardValue)
                                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                            Text(rune.die == "grd" ? "GUARD DIE" : "ATTACK DIE")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.talentHint)
                        }
                        Spacer()
                        Text(placed.map { "On \(DiceZone.of(face: $0.face).label.uppercased()) face" } ?? "Not socketed")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(placed == nil ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentGood)
                            .padding(.horizontal, LayoutConstants.spaceSM + 2)
                            .padding(.vertical, LayoutConstants.spaceXS)
                            .overlay(
                                Capsule().strokeBorder((placed == nil ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentGood).opacity(0.6), lineWidth: 1)
                            )
                    }
                    .padding(.vertical, LayoutConstants.spaceXS)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Reset

    private var resetNote: String {
        if vm.respecIsFree { return "Free now · after that, free once a week" }
        if let next = vm.nextFreeRespecAt, next > Date() {
            let days = max(1, Int(ceil(next.timeIntervalSinceNow / 86_400)))
            return "Free again in \(days) \(days == 1 ? "day" : "days") · now \(vm.respecGemCost) gems"
        }
        return "Free once a week · then \(vm.respecGemCost) gems"
    }

    private var resetBlock: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            VStack(alignment: .leading, spacing: 2) {
                Text("RESET TALENTS")
                    .font(DarkFantasyTheme.cardTitle)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.talentBad)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(resetNote)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                vm.requestRespec()
            } label: {
                Text(vm.respecIsFree ? "FREE RESET" : "RESET · \(vm.respecGemCost) GEMS")
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(1.4)
                    .foregroundStyle(DarkFantasyTheme.talentBad)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize()
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .frame(height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                            .strokeBorder(DarkFantasyTheme.talentBad, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(vm.unlockedNodes.isEmpty || vm.isMutating)
            .opacity(vm.unlockedNodes.isEmpty ? 0.45 : 1)
        }
        .padding(LayoutConstants.spaceMS + 2)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(DarkFantasyTheme.talentBad.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .strokeBorder(DarkFantasyTheme.talentBad.opacity(0.4), lineWidth: 1)
                )
        )
    }
}

// MARK: - How talents work

struct TalentHelpSheet: View {
    let maxHeight: CGFloat
    let bottomInset: CGFloat
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TalentSheetHeader(title: "HOW TALENTS WORK", subtitle: "+1 skill point every level", onClose: onClose)
            ViewThatFits(in: .vertical) {
                content
                ScrollView(showsIndicators: false) { content }
            }
            Button("GOT IT", action: onClose)
                .buttonStyle(.primary)
                .padding(.horizontal, LayoutConstants.spaceMD + 2)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, max(bottomInset, LayoutConstants.spaceMS) + LayoutConstants.spaceSM)
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: maxHeight, alignment: .top)
        .background(TalentPanelBackground())
        .accessibilityAddTraits(.isModal)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            step(1, "Tap a glowing node to read what it gives.")
            step(2, "LEARN stages it. Nothing is spent yet, so try ideas freely.")
            step(3, "APPLY at the bottom forges everything at once.")

            title("NODES")
            HStack(alignment: .top, spacing: LayoutConstants.spaceXS) {
                kindCell(.stat, "STAT", "3 ranks")
                kindCell(.talent, "TALENT", "3 ranks")
                kindCell(.rune, "RUNE", "for a die")
                kindCell(.keystone, "KEYSTONE", "bonus + rune")
                kindCell(.ultimate, "ULTIMATE", "big + rune")
            }

            title("STATES")
            HStack(alignment: .top, spacing: LayoutConstants.spaceXS) {
                stateCell("Locked", lit: false, staged: false, locked: true, ring: nil)
                stateCell("Can learn", lit: false, staged: false, locked: false, ring: DarkFantasyTheme.talentVein)
                stateCell("Staged", lit: true, staged: true, locked: false, ring: DarkFantasyTheme.talentStaged)
                stateCell("Learned", lit: true, staged: false, locked: false, ring: nil)
            }

            title("PATHS")
            Text("Every banner is a way to fight. Talents run down under their banner; a keystone crowns a path and opens an ultimate. Runes go on your dice in the Dice tab.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, LayoutConstants.spaceMD + 2)
        .padding(.bottom, LayoutConstants.spaceSM)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            Text("\(n)")
                .font(DarkFantasyTheme.talentStepNumber)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(width: 26, height: 26)
                .background(Circle().fill(DarkFantasyTheme.gold))
            Text(text)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.talentCardTag)
            .tracking(1.6)
            .foregroundStyle(DarkFantasyTheme.talentHint)
            .padding(.top, LayoutConstants.spaceMS)
    }

    private func kindCell(_ kind: TalentNodeKind, _ name: String, _ note: String) -> some View {
        let icon: String = {
            switch kind {
            case .rune: return "rune-warrior-mail"
            case .keystone: return "rune-warrior-frenzy"
            case .ultimate: return "rune-warrior-beast"
            case .stat: return "talent-warrior-found-vitality"
            case .talent: return "talent-warrior-crus-aegis"
            }
        }()
        return VStack(spacing: LayoutConstants.spaceXS) {
            TalentCardArt(kind: kind, icon: UIImage(named: icon) != nil ? icon : nil, lit: kind != .rune, size: 48)
            Text(name)
                .font(DarkFantasyTheme.talentLabelFont)
                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(note)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentHint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func stateCell(_ name: String, lit: Bool, staged: Bool, locked: Bool, ring: Color?) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            TalentCardArt(kind: .stat, icon: UIImage(named: "talent-warrior-found-wards") != nil ? "talent-warrior-found-wards" : nil,
                          lit: lit, staged: staged, locked: locked, size: 54)
                .background(
                    Circle()
                        .strokeBorder(ring ?? .clear, lineWidth: 2)
                        .frame(width: 64, height: 64)
                )
            Text(name)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Title row of the tree's sheets: name, one line under it, the close button.
struct TalentSheetHeader: View {
    let title: String
    let subtitle: String
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(DarkFantasyTheme.talentPanelEdge.opacity(0.6))
                .frame(width: 40, height: 5)
                .padding(.top, LayoutConstants.spaceSM)
                .accessibilityHidden(true)
            HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(DarkFantasyTheme.talentSheetTitle)
                        .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.talentMuted)
                }
                Spacer(minLength: 0)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.closeButton)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, LayoutConstants.spaceMD + 2)
            .padding(.top, LayoutConstants.spaceMS)
            .padding(.bottom, LayoutConstants.spaceXS)
        }
    }
}
