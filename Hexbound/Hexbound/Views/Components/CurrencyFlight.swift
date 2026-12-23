import SwiftUI
import UIKit

// The «Поток» channel of the notification system (2026-12-18, Art: "when you
// sell something there must be the sound of coins and coins flying into the
// wallet … not just a dull widget at the bottom").
//
// Something went up or down, so it flies to where it lives: coins leave the sold
// item's cell and land in the wallet one by one, each with its clink, and the
// counter catches up as they land. Spending runs the other way. When the hero
// can't pay, the wallet itself answers (the «Отказ» channel): it shakes, turns
// red and says how much is missing.
//
// This file is the model. `CurrencyFlightOverlay` draws the coins at the app's
// root; `WalletCounter` (inside a `CurrencyDisplay` marked `.wallet()`) is where
// they land.

/// What flies.
enum FlightCurrency: String, CaseIterable, Sendable {
    case gold
    case gems

    /// The flying piece.
    var asset: String {
        switch self {
        case .gold: return "rush2-fx-coin"
        case .gems: return "icon-gems"
        }
    }

    /// The flying piece's size.
    var pieceSize: CGFloat {
        switch self {
        case .gold: return 26
        case .gems: return 24
        }
    }

    /// The wallet icon coins land on.
    var walletAnchor: String { "wallet-\(rawValue)" }
    /// The wallet's icon and number together.
    var walletFrameAnchor: String { "wallet-\(rawValue)-frame" }

    var unit: String {
        switch self {
        case .gold: return "gold"
        case .gems: return "gems"
        }
    }
}

/// One burst of coins on its way.
struct CurrencyFlight: Identifiable {
    enum Direction: Sendable {
        /// From somewhere on screen into the wallet (a sale, a reward).
        case intoWallet
        /// Out of the wallet to what was bought.
        case outOfWallet
    }

    struct Coin: Identifiable {
        let id: Int
        /// When the coin shows up, leaves and arrives — seconds from the flight's start.
        let appear: Double
        let launch: Double
        let land: Double
        /// Into the wallet: where the coin pops out to, from the source.
        /// Out of the wallet: where it lands, from the target.
        let scatter: CGSize
        /// How far the arc bulges sideways.
        let bulge: CGFloat
        /// So the coins do not flip in step.
        let flipPhase: Double
    }

    /// Where a coin is at a moment of its flight.
    struct CoinState {
        var point: CGPoint
        var scale: CGFloat
        /// Horizontal squeeze of a flipping coin, 0.12…1.
        var flip: CGFloat
        var opacity: Double
    }

    let id = UUID()
    let currency: FlightCurrency
    let direction: Direction
    /// Global coordinates.
    let from: CGPoint
    let to: CGPoint
    let coins: [Coin]
    let started: Date

    /// Seconds from `started` until the last coin is gone.
    var life: Double {
        (coins.map(\.land).max() ?? 0) + MotionConstants.flightLandFade + 0.05
    }

    func state(of coin: Coin, at time: Double) -> CoinState? {
        guard time >= coin.appear, time <= coin.land + MotionConstants.flightLandFade else { return nil }
        let flipTurn = (time + coin.flipPhase) / MotionConstants.flightCoinFlip
        let flip: CGFloat = currency == .gold ? CGFloat(max(0.12, abs(cos(flipTurn * .pi)))) : 1
        let fade = time > coin.land
            ? max(0, 1 - (time - coin.land) / MotionConstants.flightLandFade)
            : min(1, (time - coin.appear) / 0.05)

        switch direction {
        case .intoWallet:
            let popped = CGPoint(x: from.x + coin.scatter.width, y: from.y + coin.scatter.height)
            if time < coin.launch {
                // Pop out of the cell, then hang for a moment.
                let u = min(1, (time - coin.appear) / MotionConstants.flightPop)
                let eased = CGFloat(1 - pow(1 - u, 3))
                let settle = CGFloat(max(0, time - coin.appear - MotionConstants.flightPop) * 12)
                return CoinState(
                    point: CGPoint(
                        x: from.x + coin.scatter.width * eased,
                        y: from.y + coin.scatter.height * eased + min(4, settle)
                    ),
                    scale: 0.3 + 0.7 * eased,
                    flip: flip,
                    opacity: fade
                )
            }
            // Fall into the wallet along an arc, faster and faster.
            let v = min(1, (time - coin.launch) / max(0.01, coin.land - coin.launch))
            let eased = CGFloat(v * v)
            let start = CGPoint(x: popped.x, y: popped.y + 4)
            return CoinState(
                point: Self.arc(from: start, to: to, bulge: coin.bulge, at: eased),
                scale: 1 - 0.45 * eased,
                flip: flip,
                opacity: fade
            )

        case .outOfWallet:
            // Out of the wallet, slowing down onto what was bought.
            let v = min(1, (time - coin.launch) / max(0.01, coin.land - coin.launch))
            let eased = CGFloat(1 - pow(1 - v, 2))
            let end = CGPoint(x: to.x + coin.scatter.width, y: to.y + coin.scatter.height)
            return CoinState(
                point: Self.arc(from: from, to: end, bulge: coin.bulge, at: eased),
                scale: CGFloat(0.55 + 0.45 * min(1, v / 0.3)),
                flip: flip,
                opacity: fade
            )
        }
    }

    /// A point on the arc from `a` to `b`: the middle is lifted and pushed sideways.
    private static func arc(from a: CGPoint, to b: CGPoint, bulge: CGFloat, at t: CGFloat) -> CGPoint {
        let control = CGPoint(x: (a.x + b.x) / 2 + bulge, y: (a.y + b.y) / 2 - 22)
        let u = 1 - t
        return CGPoint(
            x: u * u * a.x + 2 * u * t * control.x + t * t * b.x,
            y: u * u * a.y + 2 * u * t * control.y + t * t * b.y
        )
    }
}

/// "+75" beside the wallet.
struct WalletGainTag: Identifiable {
    let id = UUID()
    let currency: FlightCurrency
    /// Signed: a gain is positive.
    let amount: Int
    /// The wallet's frame when the tag was raised, global.
    let wallet: CGRect
    let started: Date
}

/// The wallet answers "you can't pay": how much is missing.
struct WalletRefusal: Identifiable {
    let id = UUID()
    let currency: FlightCurrency
    let missing: Int
    let wallet: CGRect
    let started: Date
}

/// Dust where a sold item lay.
struct FlightPuff: Identifiable {
    let id = UUID()
    let at: CGPoint
    let started: Date
}

@MainActor @Observable
final class CurrencyFlightCenter {
    /// Bursts of coins in the air.
    private(set) var flights: [CurrencyFlight] = []
    /// What the wallet adds to the real balance while coins are in the air: below
    /// zero while a gain is still flying in, above zero while spent coins have not left.
    private(set) var offset: [FlightCurrency: Int] = [:]
    /// Ticks when a coin lands in the wallet or leaves it: the icon hops.
    private(set) var beat: [FlightCurrency: Int] = [:]
    private(set) var tags: [WalletGainTag] = []
    private(set) var refusal: WalletRefusal?
    private(set) var puffs: [FlightPuff] = []

    @ObservationIgnored private var flightTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var refusalTask: Task<Void, Never>?

    // MARK: - Gain

    /// The balance went up (and was already credited): coins fly from `source` into
    /// the wallet and the counter catches up as they land.
    ///
    /// Returns `false` when this screen has no wallet to fly to — say it another way
    /// (the ribbon). Read `source` before the view it names goes away.
    @discardableResult
    func gain(_ currency: FlightCurrency, amount: Int, from source: String?) -> Bool {
        guard amount > 0, let wallet = FlightAnchors.shared.frame(currency.walletAnchor) else { return false }
        let frame = FlightAnchors.shared.frame(currency.walletFrameAnchor) ?? wallet
        let origin = source.flatMap { FlightAnchors.shared.frame($0) }

        guard let origin, !UIAccessibility.isReduceMotionEnabled else {
            // Nothing to fly from, or motion is off: the counter jumps and says by how much.
            pulse(currency)
            raiseTag(currency, amount: amount, wallet: frame)
            SFXManager.shared.play(.coinsJingle)
            HapticManager.success()
            return true
        }

        let from = CGPoint(x: origin.midX, y: origin.midY)
        let to = CGPoint(x: wallet.midX, y: wallet.midY)
        let count = Self.coinCount(currency, amount: amount)
        let coins: [CurrencyFlight.Coin] = (0..<count).map { i in
            // A fan over the top of the cell, left to right.
            let spread: Double = count > 1 ? Double(i) / Double(count - 1) : 0.5
            let angle: Double = (-165 + 150 * spread + Double.random(in: -8...8)) * .pi / 180
            let radius = Double.random(in: 30...48)
            let launch = MotionConstants.flightFirstLaunch + Double(i) * MotionConstants.flightLaunchStagger
            return CurrencyFlight.Coin(
                id: i,
                appear: Double(i) * MotionConstants.flightPopStagger,
                launch: launch,
                land: launch + MotionConstants.flightTravel,
                scatter: CGSize(width: radius * cos(angle), height: radius * sin(angle) * 0.9),
                bulge: i.isMultiple(of: 2) ? -18 : 26,
                flipPhase: Double(i) * 0.13
            )
        }
        let flight = CurrencyFlight(currency: currency, direction: .intoWallet, from: from, to: to, coins: coins, started: Date())
        flights.append(flight)
        offset[currency, default: 0] -= amount
        addPuff(at: from)

        let shares = Self.shares(of: amount, into: count)
        flightTasks[flight.id] = Task { [weak self] in
            var elapsed = 0.0
            var raised = false
            for (index, coin) in coins.enumerated() {
                try? await Task.sleep(for: .seconds(max(0, coin.land - elapsed)))
                elapsed = coin.land
                guard let self, !Task.isCancelled else { return }
                self.offset[currency, default: 0] += shares[index]
                self.pulse(currency)
                // A clink for every coin, a tick in the hand for every other one.
                SFXManager.shared.play(.coinDrop)
                if index.isMultiple(of: 2) { HapticManager.light() }
                if !raised {
                    raised = true
                    self.raiseTag(currency, amount: amount, wallet: frame)
                }
            }
            try? await Task.sleep(for: .seconds(MotionConstants.flightLandFade + 0.05))
            guard let self, !Task.isCancelled else { return }
            SFXManager.shared.play(.coinsJingle)
            HapticManager.success()
            self.finish(flight.id)
        }
        return true
    }

    // MARK: - Spend

    /// The balance went down (and was already charged): coins leave the wallet for
    /// `target` and the counter runs down as they go.
    ///
    /// Returns `false` when this screen has no wallet or nowhere to fly to.
    @discardableResult
    func spend(_ currency: FlightCurrency, amount: Int, to target: String?) -> Bool {
        guard amount > 0,
              !UIAccessibility.isReduceMotionEnabled,
              let wallet = FlightAnchors.shared.frame(currency.walletAnchor),
              let goal = target.flatMap({ FlightAnchors.shared.frame($0) }) else { return false }

        let from = CGPoint(x: wallet.midX, y: wallet.midY)
        let to = CGPoint(x: goal.midX, y: goal.midY)
        let count = Self.coinCount(currency, amount: amount)
        let coins: [CurrencyFlight.Coin] = (0..<count).map { i in
            let launch = Double(i) * MotionConstants.flightSpendStagger
            return CurrencyFlight.Coin(
                id: i,
                appear: launch,
                launch: launch,
                land: launch + MotionConstants.flightTravel,
                scatter: CGSize(width: Double.random(in: -12...12), height: Double.random(in: -10...10)),
                bulge: i.isMultiple(of: 2) ? 22 : -16,
                flipPhase: Double(i) * 0.13
            )
        }
        let flight = CurrencyFlight(currency: currency, direction: .outOfWallet, from: from, to: to, coins: coins, started: Date())
        flights.append(flight)
        offset[currency, default: 0] += amount

        let shares = Self.shares(of: amount, into: count)
        flightTasks[flight.id] = Task { [weak self] in
            var elapsed = 0.0
            for (index, coin) in coins.enumerated() {
                try? await Task.sleep(for: .seconds(max(0, coin.launch - elapsed)))
                elapsed = coin.launch
                guard let self, !Task.isCancelled else { return }
                self.offset[currency, default: 0] -= shares[index]
                self.pulse(currency)
            }
            try? await Task.sleep(for: .seconds(MotionConstants.flightTravel + MotionConstants.flightLandFade + 0.05))
            guard let self, !Task.isCancelled else { return }
            self.finish(flight.id)
        }
        return true
    }

    // MARK: - Refusal

    /// The hero can't pay: the wallet shakes, turns red and shows what is missing.
    ///
    /// Returns `false` when this screen has no wallet — say it another way.
    @discardableResult
    func refuse(_ currency: FlightCurrency, missing: Int) -> Bool {
        guard let frame = FlightAnchors.shared.frame(currency.walletFrameAnchor) else { return false }
        refusalTask?.cancel()
        let raised = WalletRefusal(currency: currency, missing: max(0, missing), wallet: frame, started: Date())
        refusal = raised
        SFXManager.shared.play(.uiError)
        HapticManager.error()
        refusalTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.walletRefusalLife))
            guard let self, !Task.isCancelled, self.refusal?.id == raised.id else { return }
            self.refusal = nil
        }
        return true
    }

    // MARK: - Settle

    /// The server said no after all (the balance was rolled back): stop the coins
    /// and let the wallet show the real balance at once.
    func settle(_ currency: FlightCurrency) {
        for flight in flights where flight.currency == currency {
            flightTasks[flight.id]?.cancel()
            flightTasks[flight.id] = nil
        }
        flights.removeAll { $0.currency == currency }
        tags.removeAll { $0.currency == currency }
        offset[currency] = 0
    }

    // MARK: - Pieces

    private func finish(_ id: UUID) {
        guard let flight = flights.first(where: { $0.id == id }) else { return }
        flightTasks[id] = nil
        flights.removeAll { $0.id == id }
        // The last flight of a currency leaves no remainder behind, whatever the rounding.
        if !flights.contains(where: { $0.currency == flight.currency }) {
            offset[flight.currency] = 0
        }
    }

    private func pulse(_ currency: FlightCurrency) {
        beat[currency, default: 0] += 1
    }

    private func raiseTag(_ currency: FlightCurrency, amount: Int, wallet: CGRect) {
        let tag = WalletGainTag(currency: currency, amount: amount, wallet: wallet, started: Date())
        tags.append(tag)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.walletTagLife))
            self?.tags.removeAll { $0.id == tag.id }
        }
    }

    private func addPuff(at point: CGPoint) {
        let puff = FlightPuff(at: point, started: Date())
        puffs.append(puff)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.flightPuffLife))
            self?.puffs.removeAll { $0.id == puff.id }
        }
    }

    /// A handful for small sums, a full fan for large ones.
    private static func coinCount(_ currency: FlightCurrency, amount: Int) -> Int {
        switch currency {
        case .gems:
            return max(1, min(amount, 6))
        case .gold:
            if amount < 10 { return max(1, min(amount, 3)) }
            if amount < 50 { return 5 }
            if amount < 200 { return 7 }
            return 9
        }
    }

    /// `amount` split over `count` coins; the first ones carry the remainder.
    private static func shares(of amount: Int, into count: Int) -> [Int] {
        guard count > 0 else { return [] }
        let base = amount / count
        let extra = amount % count
        return (0..<count).map { base + ($0 < extra ? 1 : 0) }
    }
}
