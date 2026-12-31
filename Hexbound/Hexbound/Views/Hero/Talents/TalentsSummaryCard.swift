//
//  TalentsSummaryCard.swift
//  Hexbound
//
//  The points strip over the talent tree (2026-12-18 redesign): skill points
//  left (after anything staged), how they come in, and the two ways out of the
//  tree — BUILD (what the tree gives you) and ? (how it works).
//

import SwiftUI

struct TalentsSummaryCard: View {
    let pointsLeft: Int
    let stagedSP: Int
    /// The tree hasn't loaded yet — don't claim "0 SKILL POINTS" for the
    /// ~2 s before the real count arrives (QA 2026-12-20, B25).
    var isLoading: Bool = false
    /// A press the hero couldn't pay for: the strip shakes, burns red and says
    /// how many points are missing (2026-12-27, Art: "light up why I can't").
    var refusal: PassiveTreeViewModel.PointsRefusal? = nil
    /// The level that brings the missing points.
    var refusalLevel: Int? = nil
    let onBuild: () -> Void
    let onHelp: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shakes = false

    private var subline: String {
        if let refusal {
            let need = tr("Need \(refusal.missing) more", "Нужно ещё \(refusal.missing)")
            return refusalLevel.map { tr("\(need) · level \($0)", "\(need) · уровень \($0)") } ?? need
        }
        return stagedSP > 0 ? tr("\(stagedSP) SP staged", "В наброске: \(stagedSP) оч.") : tr("+1 every level", "+1 за каждый уровень")
    }

    private var sublineInk: Color {
        if refusal != nil { return DarkFantasyTheme.itemSlotPriceShort }
        return stagedSP > 0 ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentMuted
    }

    private var pointsInk: Color {
        if refusal != nil { return DarkFantasyTheme.itemSlotPriceShort }
        return !isLoading && pointsLeft > 0 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Rectangle()
                .fill(DarkFantasyTheme.goldGradient)
                .frame(width: 14, height: 14)
                .rotationEffect(.degrees(45))
                .shadow(color: DarkFantasyTheme.goldGlow, radius: 6)
                .accessibilityHidden(true)

            // By their ink: a tall number over a small line sat low in the strip,
            // the small one on its rim (Art, 2026-12-28).
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                    Text(isLoading ? "–" : "\(pointsLeft)")
                        .font(DarkFantasyTheme.talentHudPoints)
                        .foregroundStyle(pointsInk)
                        .monospacedDigit()
                        .inkLine(30 * DarkFantasyTheme.numeralCapHeight)
                    Text(!isLoading && pointsLeft == 1 ? tr("SKILL POINT", "ОЧКО ТАЛАНТОВ") : tr("SKILL POINTS", "ОЧКИ ТАЛАНТОВ"))
                        .font(DarkFantasyTheme.talentLabelFont)
                        .tracking(2)
                        .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                        .inkLine(16 * DarkFantasyTheme.numeralCapHeight)
                }
                Text(subline)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(sublineInk)
                    .minimumScaleFactor(0.9)
                    .inkLine(16 * DarkFantasyTheme.bodyCapHeight)
            }
            .screenShake(trigger: $shakes, intensity: 6)
            .animation(.easeOut(duration: MotionConstants.fast), value: refusal)
            .onChange(of: refusal?.id) { _, id in
                if id != nil && !reduceMotion { shakes = true }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)

            Button(tr("Build", "Билд"), action: onBuild)
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                .accessibilityLabel("Your build")

            Button(action: onHelp) {
                Text("?")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
            }
            .buttonStyle(.forgedIcon(.iron, size: 44))
            .accessibilityLabel("How talents work")
        }
        // On the kit's forged panel, inside the screen margins: the strip used
        // to run edge to edge on a flat gradient (2026-12-19 polish pass).
        .padding(.leading, LayoutConstants.spaceLG)
        .padding(.trailing, LayoutConstants.spaceMD)
        .frame(height: 80)
        .forgedPanel(small: true)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.vertical, LayoutConstants.spaceXS)
    }
}
