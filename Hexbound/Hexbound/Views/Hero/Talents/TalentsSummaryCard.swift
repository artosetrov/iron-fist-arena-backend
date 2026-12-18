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

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                    Text("\(pointsLeft)")
                        .font(DarkFantasyTheme.talentHudPoints)
                        .foregroundStyle(pointsLeft > 0 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                        .monospacedDigit()
                    Text(pointsLeft == 1 ? "SKILL POINT" : "SKILL POINTS")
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

            Button(action: onBuild) {
                Text("BUILD")
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .frame(height: 44)
                    .background(hudButtonBackground)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Your build")

            Button(action: onHelp) {
                Text("?")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .frame(width: 44, height: 44)
                    .background(hudButtonBackground)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("How talents work")
        }
        .padding(.leading, LayoutConstants.spaceMD + 2)
        .padding(.trailing, LayoutConstants.spaceMS)
        .frame(height: 64)
        .background(
            LinearGradient(
                colors: [DarkFantasyTheme.talentPanelTop.opacity(0.97), DarkFantasyTheme.talentPanelBottom.opacity(0.95)],
                startPoint: .top, endPoint: .bottom
            )
        )
        .overlay(alignment: .top) { Rectangle().fill(DarkFantasyTheme.talentBlockEdge).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(DarkFantasyTheme.talentBlockEdge).frame(height: 1) }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 10, y: 8)
    }

    private var hudButtonBackground: some View {
        RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
            .fill(DarkFantasyTheme.talentBlockFill.opacity(0.6))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .strokeBorder(DarkFantasyTheme.talentPanelEdge.opacity(0.7), lineWidth: 1)
            )
    }
}
