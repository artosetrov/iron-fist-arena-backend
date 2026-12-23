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
            TalentSheetHeader(title: "Your Build", subtitle: headline, onClose: onClose)
            ViewThatFits(in: .vertical) {
                content
                TalentPanelScroll { content }
            }
        }
        .talentPanel(maxHeight: maxHeight, bottomInset: bottomInset)
        .accessibilityAddTraits(.isModal)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            sectionTitle("PATHS")
            ForEach(layout.lanes) { lane in laneRow(lane) }
            statSections
            runeSection
            resetBlock
                .padding(.top, LayoutConstants.spaceMS)
        }
        .padding(.horizontal, TalentPanelMetrics.inset)
        .padding(.bottom, LayoutConstants.spaceSM)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var headline: String {
        let spent = vm.spentPoints
        let earned = spent + vm.passivePointsAvailable
        return "\(spent) of \(earned) points spent · \(vm.passivePointsAvailable) left"
    }

    private func sectionTitle(_ text: String) -> some View {
        StatGroupHeader(text)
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
                    .frame(width: 26, height: 33)
                    .accessibilityHidden(true)
            } else {
                Color.clear.frame(width: 26, height: 33)
            }
            Text(lane.style.name)
                .font(DarkFantasyTheme.talentLaneName)
                .tracking(1)
                .foregroundStyle(lane.style.color)
                .frame(width: 112, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            ForgedProgressBar(fraction: fraction, height: 20, tint: lane.style.color)
            Text("\(spent) / \(total) SP")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentMuted)
                .monospacedDigit()
        }
        .frame(minHeight: 36)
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
                    VStack(spacing: 0) {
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
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .padding(.vertical, LayoutConstants.spaceMS)
                    .forgedWell()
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
                                .frame(width: 28, height: 35)
                                .frame(width: 50, height: 50)
                                .background(ForgedIconPlate(kind: .iron))
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(rune.name)
                                .font(DarkFantasyTheme.itemCardValue)
                                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                            Text(rune.die == "grd" ? "Guard Die" : "Attack Die")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.talentHint)
                        }
                        Spacer()
                        ForgedTag(
                            text: placed.map { "\(DiceZone.of(face: $0.face).label.capitalized) Face" } ?? "Not Socketed",
                            ink: placed == nil ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentGood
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
                Text("Reset Talents")
                    .font(DarkFantasyTheme.cardTitle)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.talentBad)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(resetNote)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(vm.respecIsFree ? "Free Reset" : "Reset · \(vm.respecGemCost) Gems") {
                vm.requestRespec()
            }
            .buttonStyle(.dangerCompact)
            .fixedSize(horizontal: true, vertical: false)
            .frame(minHeight: 44)
            .disabled(vm.unlockedNodes.isEmpty || vm.isMutating)
        }
        .padding(LayoutConstants.spaceMD)
        .forgedWell(tint: DarkFantasyTheme.talentBad)
    }
}

// MARK: - How talents work

struct TalentHelpSheet: View {
    let maxHeight: CGFloat
    let bottomInset: CGFloat
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TalentSheetHeader(title: "How Talents Work", subtitle: "+1 skill point every level", onClose: onClose)
            ViewThatFits(in: .vertical) {
                content
                TalentPanelScroll { content }
            }
            Button("Got It", action: onClose)
                .buttonStyle(.primary)
                .padding(.horizontal, TalentPanelMetrics.inset)
                .padding(.top, LayoutConstants.spaceSM)
        }
        .talentPanel(maxHeight: maxHeight, bottomInset: bottomInset)
        .accessibilityAddTraits(.isModal)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            step(1, "Tap a glowing node to read what it gives.")
            step(2, "Learn stages it. Nothing is spent yet, so try ideas freely.")
            step(3, "Apply at the bottom forges everything at once.")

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
        .padding(.horizontal, TalentPanelMetrics.inset)
        .padding(.bottom, LayoutConstants.spaceSM)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            Text("\(n)")
                .font(DarkFantasyTheme.talentStepNumber)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(width: 30, height: 30)
                .background(ForgedIconPlate(kind: .gold))
            Text(text)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ text: String) -> some View {
        StatGroupHeader(text)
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
            .padding(.horizontal, TalentPanelMetrics.inset)
            .padding(.bottom, LayoutConstants.spaceXS)
        }
    }
}
