import SwiftUI

// The STATUS side of another player's profile, on the pieces of your own hero's
// STATUS tab (2026-12-24, Art: "use the ready elements from my own profile").

/// The numbers the stats add up to, as one ledger on a forged panel. Hero STATUS
/// and another player's profile.
struct ForgedLedger: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Text(row.0)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderName.opacity(0.85))
                    Spacer()
                    Text(row.1)
                        .font(DarkFantasyTheme.statLedgerValue)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.easeOut(duration: MotionConstants.tickUpShort), value: row.1)
                }
                .frame(height: 40)
                .accessibilityElement(children: .combine)

                if index < rows.count - 1 {
                    ForgedDivider(showsBoss: false, railHeight: 5)
                        .opacity(0.5)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .forgedPanel()
    }
}

/// One of his stats on the hero's stat plate: sign, name, MAIN tag, total, bar,
/// and how it stands against yours.
struct RivalStatPlate: View {
    let stat: StatType
    let value: Int
    /// Your own number; nil on your own profile.
    let mine: Int?
    let characterClass: CharacterClass
    /// One scale for every bar, so the plates compare.
    let scale: Double

    var body: some View {
        HStack(spacing: 14) {
            Image(decorative: stat.iconAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 36, height: 36)
                .frame(width: 58, height: 58)
                .background {
                    ForgedIconPlate(kind: .round)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
                }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(stat.fullName)
                        .font(DarkFantasyTheme.statPlateName)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.statNameInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if StatType.primaryStats(for: characterClass).contains(stat) {
                        ForgedTag(text: "MAIN", ink: DarkFantasyTheme.goldBright, height: 24)
                    }
                    Spacer(minLength: 2)
                    Text("\(value)")
                        .font(DarkFantasyTheme.statPlateTotal)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .monospacedDigit()
                }

                ForgedProgressBar(fraction: Double(value) / max(1, scale), height: 22)

                if let mine {
                    HStack {
                        Text("You: \(mine)")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.ladderSub)
                        Spacer(minLength: 4)
                        Text(verdict(mine).text)
                            .font(DarkFantasyTheme.statPlateEffect)
                            .foregroundStyle(verdict(mine).ink)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .forgedPanel(small: true)
        .accessibilityElement(children: .combine)
    }

    private func verdict(_ mine: Int) -> (text: String, ink: Color) {
        let gap = value - mine
        if gap > 0 { return ("\(gap) more than you", DarkFantasyTheme.statLossInk) }
        if gap < 0 { return ("\(-gap) less than you", DarkFantasyTheme.statWinInk) }
        return ("Even", DarkFantasyTheme.statEffectInk)
    }
}
