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
    let onBuild: () -> Void
    let onHelp: () -> Void

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Rectangle()
                .fill(DarkFantasyTheme.goldGradient)
                .frame(width: 14, height: 14)
                .rotationEffect(.degrees(45))
                .shadow(color: DarkFantasyTheme.goldGlow, radius: 6)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: -6) {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                    Text(isLoading ? "–" : "\(pointsLeft)")
                        .font(DarkFantasyTheme.talentHudPoints)
                        .foregroundStyle(!isLoading && pointsLeft > 0 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                        .monospacedDigit()
                    Text(!isLoading && pointsLeft == 1 ? "SKILL POINT" : "SKILL POINTS")
                        .font(DarkFantasyTheme.talentLabelFont)
                        .tracking(2)
                        .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                }
                Text(stagedSP > 0 ? "\(stagedSP) SP staged" : "+1 every level")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(stagedSP > 0 ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentMuted)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)

            Button("Build", action: onBuild)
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
