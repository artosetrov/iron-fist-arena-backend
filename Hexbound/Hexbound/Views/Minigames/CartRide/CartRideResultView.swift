import SwiftUI

/// The end of a ride: a mine reward card with the cart itself on it, heaped,
/// tipped over or empty; then the secret chest, if the ride broke its wall.
///
/// The ride settles behind the card. The amount shown is what the server will
/// pay by the same rule; its answer corrects the number if it differs, and
/// nothing is collected before it. A lost connection offers to try again.
struct CartRideResultView: View {
    let report: CartRideReport
    let maxGold: Int
    let tipKeepPercent: Int
    let pieces: Int
    let boulders: Int
    let bestBefore: Int
    let pity: Int?
    let onSettle: (CartRideReport) async throws -> CartRidePayout
    let onClose: () -> Void

    @Environment(AppState.self) private var appState: AppState?
    @State private var payout: CartRidePayout?
    @State private var problem: String?
    @State private var isSettling = false
    @State private var showsChest = false
    @State private var burst = false

    private var expected: Int {
        let kept = report.tipped
            ? Int((Double(report.goldCarried) * Double(tipKeepPercent) / 100).rounded(.down))
            : report.goldCarried
        return min(maxGold, kept)
    }
    private var paid: Int { payout?.rideGold ?? expected }
    private var gems: Int { payout?.rideGems ?? (report.gem ? 1 : 0) }
    private var hasLoot: Bool { paid > 0 || gems > 0 }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()

            if showsChest, let chest = payout?.chest {
                SecretChestView(prize: chest, chestsToGear: chestsToGear, onTake: onClose)
                    .transition(.opacity)
            } else {
                card.transition(.opacity)
            }
        }
        .task { await settle() }
        .onAppear {
            SFXManager.shared.play(.uiRewardClaim)
            if hasLoot, !report.tipped { burst = true }
        }
    }

    private var chestsToGear: Int? {
        guard let pity, let payout else { return nil }
        return max(1, pity - payout.chestsSinceGear)
    }

    // MARK: Card

    private var card: some View {
        RewardCardStage { width, artRatio in
            RewardCard(
                family: .mine,
                tier: tier,
                dimmed: !hasLoot,
                art: .object(cart, fill: 0.82),
                width: width,
                artRatio: artRatio,
                header: {
                    RewardCardTitle(
                        title: title,
                        subtitle: subtitle,
                        color: report.tipped || !hasLoot ? DarkFantasyTheme.danger : DarkFantasyTheme.goldBright
                    )
                    .rewardBurst(isActive: $burst, style: .gold)
                },
                content: { content },
                actions: { footer }
            )
        }
    }

    /// How deep it went is what a ride is worth; the bottom is gold.
    private var tier: RewardCardTier {
        guard hasLoot else { return .iron }
        switch report.depth {
        case CartTuning.depthCount: return report.tipped ? .silver : .gold
        case 2: return report.tipped ? .bronze : .silver
        default: return report.tipped ? .iron : .bronze
        }
    }

    private var cart: String {
        guard hasLoot else { return "reward-art-cart-empty" }
        return report.tipped ? "reward-art-cart-tip" : "reward-art-cart-full"
    }

    private var title: String {
        guard hasLoot else { return tr("Empty Cart", "Пустая вагонетка") }
        if report.tipped { return tr("She Tipped!", "Перевернулась!") }
        return report.depth == CartTuning.depthCount ? tr("Bottom of the Mine!", "Дно шахты!") : tr("Hauled Up", "Подняли")
    }

    private var subtitle: String {
        guard hasLoot else { return tr("Even the rat expected more", "Даже крыса ждала большего") }
        return report.tipped ? tr("\(tipKeepPercent)% of the load is yours", "\(tipKeepPercent)% груза твои") : CartRideStage.names[report.depth - 1]
    }

    private var hero: Character? { appState?.currentCharacter }

    /// Until the server answers, the balance is reckoned here: the "Total" line
    /// is there from the start, so the card does not grow under the count.
    private var content: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            RewardCells(items: [
                RewardCell.Item(kind: .gold, amount: paid, total: payout?.gold ?? (hero?.gold).map { $0 + paid }),
                RewardCell.Item(kind: .gems, amount: gems, total: payout?.gems ?? hero.map { ($0.gems ?? 0) + gems }),
            ])
            VStack(spacing: LayoutConstants.spaceXS) {
                row(tr("Pieces loaded", "Погружено кусков"), "\(pieces)")
                if boulders > 0 { row(tr("Boulders smashed", "Разбито валунов"), "\(boulders)") }
                row(paid > bestBefore ? tr("New best!", "Новый рекорд!") : tr("Best ride", "Лучший заезд"), "\(max(paid, bestBefore))")
            }
            .padding(.horizontal, LayoutConstants.spaceSM)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text(value)
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var footer: some View {
        if let problem {
            VStack(spacing: LayoutConstants.spaceSM) {
                Text(problem)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button { Task { await settle() } } label: { Text(tr("Try Again", "Ещё раз")).frame(maxWidth: .infinity) }
                    .buttonStyle(.primary)
                    .disabled(isSettling)
                Button(tr("Leave Without It", "Уйти без него"), action: onClose)
                    .buttonStyle(.ghost)
            }
        } else {
            Button {
                if payout?.chest != nil {
                    withAnimation(MotionConstants.smooth) { showsChest = true }
                } else {
                    SFXManager.shared.play(hasLoot ? .coinsJingle : .uiTap)
                    onClose()
                }
            } label: {
                Group {
                    if payout == nil {
                        ForgedCogLoader()
                    } else {
                        Text(payout?.chest != nil ? tr("Open the Chest", "Открыть сундук") : hasLoot ? tr("Collect", "Забрать") : tr("Back to the Mine", "Назад в шахту"))
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(payout == nil)
        }
    }

    private func settle() async {
        guard payout == nil, !isSettling else { return }
        isSettling = true
        problem = nil
        defer { isSettling = false }
        do {
            payout = try await onSettle(report)
        } catch is CancellationError {
            return
        } catch {
            problem = (error as? APIError)?.userMessage ?? tr("The connection dropped. Your loot is still in the cart.", "Связь пропала. Добыча всё ещё в вагонетке.")
        }
    }
}
