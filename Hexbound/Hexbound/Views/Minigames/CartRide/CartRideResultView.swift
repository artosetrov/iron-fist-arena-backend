import SwiftUI

/// The end of a ride: the gold pours out and piles up while the count climbs,
/// then the secret chest, if the ride broke its wall.
///
/// The ride settles behind the pour. What pours is what the server will pay by
/// the same rule; its answer corrects the number if it differs, and nothing is
/// collected before it. A lost connection offers to try again.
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var heap = CoinHeap()
    @State private var shown = 0
    @State private var payout: CartRidePayout?
    @State private var problem: String?
    @State private var isSettling = false
    @State private var showsChest = false

    private var expected: Int {
        let kept = report.tipped
            ? Int((Double(report.goldCarried) * Double(tipKeepPercent) / 100).rounded(.down))
            : report.goldCarried
        return min(maxGold, kept)
    }
    private var paid: Int { payout?.rideGold ?? expected }

    private var hasLoot: Bool { paid > 0 || (payout?.rideGems ?? 0) > 0 }

    private var title: String {
        if paid == 0 { return "Empty Cart" }
        if report.tipped { return "Half Is Still Loot" }
        return report.depth == CartTuning.depthCount ? "Bottom of the Mine!" : "Hauled Up"
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.88)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { heap.hurry() }

            if showsChest, let chest = payout?.chest {
                SecretChestView(prize: chest, chestsToGear: chestsToGear, onTake: onClose)
                    .transition(.opacity)
            } else {
                summary
            }
        }
        .task { await settle() }
        .onAppear {
            heap.pour(paid)
            if reduceMotion { heap.hurry() }
            SFXManager.shared.play(.uiRewardClaim)
        }
        .onChange(of: payout?.rideGold) { _, gold in
            if let gold { shown = min(shown, gold) }
        }
    }

    private var chestsToGear: Int? {
        guard let pity, let payout else { return nil }
        return max(1, pity - payout.chestsSinceGear)
    }

    // MARK: Summary

    private var summary: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            Text(title)
                .font(DarkFantasyTheme.duelVerdict)
                .foregroundStyle(report.tipped ? DarkFantasyTheme.textDanger : DarkFantasyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, LayoutConstants.spaceXL)
            Text("\(shown)")
                .font(DarkFantasyTheme.diceStrikeNumberCrit)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .monospacedDigit()
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 3)
                .accessibilityLabel("\(paid) gold")
            rows
            CoinHeapView(heap: heap) { share in
                let value = Int((Double(paid) * share).rounded())
                if value != shown { shown = value }
            }
            footer
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    private var rows: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            row("Depth reached", CartRideStage.names[report.depth - 1])
            row("Pieces loaded", "\(pieces)")
            if boulders > 0 { row("Boulders smashed", "\(boulders)") }
            if (payout?.rideGems ?? (report.gem ? 1 : 0)) > 0 { row("Gem found", "+1") }
            row(paid > bestBefore ? "New best!" : "Best ride", "\(max(paid, bestBefore))")
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel(small: true)
        .frame(maxWidth: 380)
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
            Text(problem)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textDanger)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button { Task { await settle() } } label: { Text("Try Again").frame(maxWidth: .infinity) }
                .buttonStyle(.primary)
                .disabled(isSettling)
            Button("Leave Without It", action: onClose)
                .buttonStyle(.ghost)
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
                        Text(payout?.chest != nil ? "Open the Chest" : hasLoot ? "Collect" : "Back to the Mine")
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
            problem = (error as? APIError)?.userMessage ?? "The connection dropped. Your loot is still in the cart."
        }
    }
}

// MARK: - The pile

/// Coins falling into a pile: columns of the view, each remembering its height.
final class CoinHeap {
    fileprivate struct Coin {
        var at: CGPoint
        var speed: CGVector
        var angle: Double
        let spin: Double
        let size: CGFloat
        var hasBounced = false
        var isResting = false
    }

    fileprivate private(set) var coins: [Coin] = []
    private var waiting = 0
    /// Nil until the ride's gold is known. The heap's view draws before the
    /// screen's `onAppear` pours it, and an unpoured heap is not a finished one:
    /// taken for one, it stopped the clock and left the count at 0.
    private var total: Int?
    private var owed: Double = 0
    private var columns: [CGFloat] = []
    private var lastTick: Date?
    private static let column: CGFloat = 13

    func pour(_ gold: Int) {
        let coins = min(110, max(0, gold))
        total = coins
        waiting = coins
    }

    func hurry() { owed = Double(waiting) }

    /// Share of the pour that has landed.
    fileprivate func step(to now: Date, in size: CGSize) -> Double {
        let dt = min(0.05, max(0, now.timeIntervalSince(lastTick ?? now)))
        lastTick = now
        guard let total, size.width > 40 else { return 0 }
        guard total > 0 else { return 1 }
        if columns.isEmpty { columns = Array(repeating: 0, count: Int(size.width / Self.column) + 1) }

        owed += dt * 70
        while owed >= 1, waiting > 0 {
            owed -= 1
            waiting -= 1
            let at = CGPoint(x: size.width / 2 + .random(in: -70...70), y: -30 - .random(in: 0...160))
            coins.append(Coin(at: at, speed: CGVector(dx: .random(in: -90...90), dy: .random(in: 100...300)),
                              angle: .random(in: 0...6), spin: .random(in: -8...8), size: .random(in: 24...32)))
        }
        for index in coins.indices where !coins[index].isResting {
            fall(&coins[index], dt: dt, in: size)
        }
        return Double(coins.lazy.filter(\.isResting).count) / Double(total)
    }

    private func fall(_ coin: inout Coin, dt: Double, in size: CGSize) {
        coin.speed.dy += 1500 * dt
        coin.at.x += coin.speed.dx * dt
        coin.at.y += coin.speed.dy * dt
        coin.angle += coin.spin * dt
        if coin.at.x < 14 || coin.at.x > size.width - 14 {
            coin.speed.dx *= -0.6
            coin.at.x = min(size.width - 14, max(14, coin.at.x))
        }
        let column = min(columns.count - 1, max(0, Int(coin.at.x / Self.column)))
        let ground = size.height - 14 - columns[column]
        guard coin.at.y > ground else { return }
        coin.at.y = ground
        if coin.speed.dy > 420, !coin.hasBounced {
            coin.hasBounced = true
            coin.speed.dy *= -0.32
            return
        }
        coin.isResting = true
        for (offset, rise) in [(-1, 2.4), (0, 4.6), (1, 2.4)] as [(Int, CGFloat)] where columns.indices.contains(column + offset) {
            columns[column + offset] += rise
        }
    }
}

private struct CoinHeapView: View {
    let heap: CoinHeap
    let onShare: (Double) -> Void
    @State private var isDone = false

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: isDone)) { timeline in
                let share = heap.step(to: timeline.date, in: geo.size)
                Canvas { context, _ in
                    let coin = context.resolve(Image("rush2-fx-coin"))
                    for piece in heap.coins {
                        var layer = context
                        layer.translateBy(x: piece.at.x, y: piece.at.y)
                        layer.rotate(by: .radians(piece.angle))
                        layer.draw(coin, in: CGRect(x: -piece.size / 2, y: -piece.size / 2, width: piece.size, height: piece.size))
                    }
                }
                .onChange(of: share, initial: true) { _, share in
                    onShare(share)
                    if share >= 1 {
                        isDone = true
                    } else if Int(share * 20) % 3 == 0 {
                        SFXManager.shared.play(filename: "cart_coin_\(Int.random(in: 1...6)).caf", gain: 0.35)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
