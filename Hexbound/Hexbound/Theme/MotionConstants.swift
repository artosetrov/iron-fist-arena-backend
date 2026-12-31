import SwiftUI

// MARK: - Motion System (see docs/07_ui_ux/MOTION_AND_JUICE_AUDIT.md §3)
// Unified animation constants for the entire app.
// Philosophy: feedback, storytelling, guidance — never decoration.

enum MotionConstants {

    // MARK: - Speed Tiers

    /// Instant: button press, toggle, micro-feedback (0.1–0.15s)
    static let instant: Double = 0.12
    /// Fast: tab switch, card appear, sheet open (0.2–0.3s)
    static let fast: Double = 0.25
    /// Normal: screen transition, panel slide, progress fill (0.35–0.5s)
    static let normal: Double = 0.4
    /// Reward: loot reveal, level up, rank change (0.5–0.8s)
    static let reward: Double = 0.6
    /// Epic: legendary drop, first win, rank-up ceremony (0.8–1.5s)
    static let epic: Double = 1.2

    // MARK: - Easing Presets (SwiftUI Animation)

    /// Snappy response for micro-interactions
    static let snappy = Animation.easeOut(duration: 0.2)
    /// Smooth transitions between states
    static let smooth = Animation.easeInOut(duration: 0.35)
    /// Natural spring for sheets, modals, cards
    static let spring = Animation.spring(response: 0.3, dampingFraction: 0.7)
    /// Bouncier spring for rewards, celebrations
    static let springBouncy = Animation.spring(response: 0.4, dampingFraction: 0.55)
    /// Dramatic entrance for epic reveals
    static let dramatic = Animation.spring(response: 0.5, dampingFraction: 0.6)
    /// Gentle breathing for idle ambient loops
    static let breathing = Animation.easeInOut(duration: 2.5).repeatForever(autoreverses: true)
    /// Pulse loop for attention CTAs (FIGHT button, claimable badge)
    static let pulse = Animation.easeInOut(duration: 1.8).repeatForever(autoreverses: true)
    /// A counter running out (stamina): quick enough to read as a blink.
    static let lowBlink = Animation.easeInOut(duration: 0.7).repeatForever(autoreverses: true)
    /// Slow glow for rarity ambient effects
    static let glowLoop = Animation.easeInOut(duration: 3.0).repeatForever(autoreverses: true)

    // MARK: - Button Press Scales
    // DEPRECATED: All press scales have been replaced with opacity feedback

    /// Primary gold CTA press (deprecated)
    // static let pressPrimary: CGFloat = 0.95
    /// Secondary buttons (deprecated)
    // static let pressSecondary: CGFloat = 0.97
    /// FIGHT / main action — deeper press (deprecated)
    // static let pressFight: CGFloat = 0.92
    /// Danger actions (deprecated)
    // static let pressDanger: CGFloat = 0.96
    /// Ghost / tertiary — minimal press (deprecated)
    // static let pressGhost: CGFloat = 0.98
    /// Claim / reward buttons — deepest for satisfaction (deprecated)
    // static let pressClaim: CGFloat = 0.90

    // MARK: - Card Behavior

    /// Card appearing in list/grid (slide up distance)
    static let cardSlideDistance: CGFloat = 8
    // Card press scale (deprecated — use opacity instead)
    // static let cardPress: CGFloat = 0.97
    // Card selection scale (deprecated — use opacity instead)
    // static let cardSelect: CGFloat = 1.02
    /// Stagger delay between cards in a list
    static let cardStagger: Double = 0.05

    // MARK: - Panel / Sheet

    /// Sheet slide-up from bottom
    static let sheetSpring = Animation.spring(response: 0.35, dampingFraction: 0.72)
    /// Modal center scale-in
    static let modalScaleFrom: CGFloat = 0.9
    /// Overlay background fade duration
    static let overlayFade: Double = 0.25

    // MARK: - Reward Reveal Phases

    /// Anticipation pause before reveal (screen dims)
    static let anticipationDuration: Double = 0.3
    /// Item reveal animation
    static let revealDuration: Double = 0.35
    /// Celebration burst
    static let celebrationDuration: Double = 0.4
    /// Settle into final position
    static let settleDuration: Double = 0.15

    // MARK: - Number Tick-Up

    /// Standard tick-up for gold/XP/rating
    static let tickUpDuration: Double = 0.5
    /// Short tick-up for small changes
    static let tickUpShort: Double = 0.3
    /// Extended tick-up for big numbers (level up, season summary)
    static let tickUpLong: Double = 0.8

    // MARK: - Reward Row Reveal

    /// Stagger interval between Gold → XP → Rating reveal in Victory rewards row
    static let rewardStaggerInterval: Double = 0.25
    /// Per-item fade-in duration for reward items
    static let rewardItemFadeIn: Double = 0.20
    /// Per-tick interval for Rating counter (integer-by-integer climb)
    static let ratingTickInterval: Double = 0.15
    /// Cap for Rating count-up total duration (avoid 30+ tick crawl)
    static let ratingTickMaxDuration: Double = 1.5
    /// Completion pulse opacity dip duration (no scale, opacity only)
    static let rewardCompletionPulse: Double = 0.20
    /// Rewards still being counted by the server (a dice duel's result opens
    /// before /pvp/match/complete answers): the buttons come in this long after
    /// the rewards were due, answer or not, so the card never traps the player.
    static let rewardsPendingButtonsDelay: Double = 4.0

    // MARK: - Progress Bar

    /// Minimum fill animation duration
    static let progressFillMin: Double = 0.3
    /// Duration multiplier per percentage point
    static let progressFillPerPoint: Double = 0.01
    /// Maximum fill animation duration (prevents absurdly long fills)
    static let progressFillMax: Double = 1.2

    // MARK: - Particle Counts (by rarity / context)

    static let particlesCommon: Int = 0
    static let particlesUncommon: Int = 5
    static let particlesRare: Int = 15
    static let particlesEpic: Int = 25
    static let particlesLegendary: Int = 40
    static let particlesClaim: Int = 20
    static let particlesCoinFly: Int = 8

    // MARK: - Screen Shake

    /// Standard impact shake (crit hit, boss encounter)
    static let shakeIntensity: CGFloat = 5
    /// Light shake (damage received)
    static let shakeLightIntensity: CGFloat = 3
    /// Shake cycles
    static let shakeCycles: Int = 3
    /// Shake total duration
    static let shakeDuration: Double = 0.25

    // MARK: - VS Screen / Battle Intro

    /// VS text scale-in (starts large, slams to normal)
    static let vsScaleFrom: CGFloat = 2.5
    /// VS text target scale
    static let vsScaleTo: CGFloat = 1.0
    /// VS slam duration
    static let vsSlamDuration: Double = 0.2
    /// Full intro sequence duration
    static let vsIntroTotal: Double = 1.2

    // MARK: - Tab Switch

    /// Tab content crossfade
    static let tabCrossfade: Double = 0.2
    /// Tab indicator slide
    static let tabIndicatorSlide = Animation.spring(response: 0.25, dampingFraction: 0.75)

    // MARK: - Navigation & Ceremony Timing

    /// Navigation delay: clear path before pushing new route (prevents animation conflicts)
    static let navigationDelay: Double = 0.15

    /// Ceremony phase delays (multi-step celebration sequences)
    static let ceremonyPhase1: Double = 0.3    // First element appears (title, icon)
    static let ceremonyPhase2: Double = 0.6    // Second element (subtitle, divider)
    static let ceremonyPhase3: Double = 0.8    // Main content reveal
    static let ceremonyPhase4: Double = 1.0    // Rewards / detail cards
    static let ceremonyPhase5: Double = 1.6    // Secondary content (unlocks, bonuses)
    static let ceremonyButton: Double = 1.8    // Continue/dismiss button appears
    static let ceremonySlow: Double = 2.5      // Extended ceremonies (rank up, season)
}

// MARK: - Computed Helpers

extension MotionConstants {
    /// Calculate progress bar fill duration based on percentage change
    static func progressFillDuration(deltaPercent: Double) -> Double {
        let raw = progressFillMin + (abs(deltaPercent) * progressFillPerPoint)
        return min(raw, progressFillMax)
    }

    /// Calculate stagger delay for item at index
    static func staggerDelay(index: Int) -> Double {
        Double(index) * cardStagger
    }

}

// MARK: - Item cards (2026-12-18)
extension MotionConstants {
    /// One slow turn of the light rays behind an item card's art.
    static let itemCardRaysTurn: Double = 50
    /// The art drifts up and down this far, on `breathing`.
    static let itemCardFloat: CGFloat = 4
}

// MARK: - Notifications (2026-12-18): coins in flight, the wallet, the ribbon
extension MotionConstants {
    /// Coins fan out of the sold item's cell one after another…
    static let flightPopStagger: Double = 0.03
    /// …each taking this long to pop out,
    static let flightPop: Double = 0.30
    /// then they leave for the wallet, the first after this long, one every `flightLaunchStagger`,
    static let flightFirstLaunch: Double = 0.42
    static let flightLaunchStagger: Double = 0.07
    /// and each flies this long.
    static let flightTravel: Double = 0.50
    /// Spent coins leave the wallet one every this long.
    static let flightSpendStagger: Double = 0.06
    /// Spoils fly to the hero kind by kind, the next kind this long after the last.
    static let flightSpoilStagger: Double = 0.22
    /// The hero's medallion swells for this long when a spoil lands on it.
    static let heroCatch: Double = 0.14
    /// Repair all: the next item's coins leave this long after the last one's,
    /// so the anvil rings once for each.
    static let repairItemStagger: Double = 0.18
    /// The hammer, sparks and ring on a mended item are gone after this long.
    static let repairStrikeLife: Double = 0.9
    /// A landed coin fades this fast.
    static let flightLandFade: Double = 0.10
    /// One flip of a flying coin.
    static let flightCoinFlip: Double = 0.46
    /// The wallet's icon hops for this long when a coin lands in it.
    static let walletHop: Double = 0.12
    /// The counter rolls to its next value this fast.
    static let walletRoll: Double = 0.18
    /// "+75" beside the wallet: how long it stays.
    static let walletTagLife: Double = 1.6
    /// "Need 320 more" under the wallet: how long it stays.
    static let walletRefusalLife: Double = 2.4
    /// Dust where a sold item lay.
    static let flightPuffLife: Double = 0.75
    /// The ribbon drops in on this spring and leaves on `snappy`.
    static let ribbonDrop = Animation.spring(response: 0.42, dampingFraction: 0.62)
    /// One pass of the light over a ribbon that has just dropped.
    static let ribbonGlint: Double = 0.8
}

// MARK: - Duel strike (2026-12-18): one blow, always in this order
extension MotionConstants {
    /// The dice lie still this long before the choice modal opens over them.
    static let choiceBeat: Double = 0.35
    /// …and this much longer when a guard is broken: the goblin drops onto the die.
    static let choiceGoblinBeat: Double = 0.7
    /// The round's choice window and the dark under it come and go.
    static let choiceFade: Double = 0.2
    /// The dice fly from the table into the window, the lower lane's a little later.
    static let choiceFlight: Double = 0.52
    static let choiceFlightStagger: Double = 0.18
    /// Nothing to press: the dice are read this long, then the round is fought.
    static let choiceSkipped: Double = 0.9
    /// A turn against another player's hero, seconds, and when the digits come out.
    static let choiceClock: Double = 15
    static let choiceCountdown = 3
    /// Not enough Focus: the price hangs on the zone, the empty sockets burn.
    static let focusRefusalHold: Double = 2.4
    /// A Focus crystal won: it drops from over the row into its socket, hops, and
    /// its light dies out. The next one of the same gain follows a beat later.
    static let focusDrop: Double = 0.30
    static let focusSettle: Double = 0.18
    static let focusGlow: Double = 0.55
    static let focusDropStagger: Double = 0.14
    /// The fight is over: the board stays a moment under the finale, then fades.
    static let duelTableStays: Double = 0.3
    static let duelTableFade: Double = 0.6
    /// The blow lands and everything holds: this is where its weight comes from.
    static let strikeHitStop: Double = 0.06
    static let strikeHitStopCrit: Double = 0.09
    /// The strike die's way to the portrait (`DiceTableScene.throwStrike`): its lift, then
    /// its flight. The weapon swings and the mage's bolt flies in the same time.
    static let strikeWindup: Double = 0.15
    static let strikeFlight: Double = 0.43
    /// The streak of the swing fades this fast once the hold is over.
    static let strikeSlashFade: Double = 0.10
    /// The element's burst springs open, settles, then thins out.
    static let strikeBurstIn: Double = 0.16
    static let strikeBurstSettle: Double = 0.40
    static let strikeBurstLife: Double = 0.72
    /// White sparks over the burst.
    static let strikeSparksLife: Double = 0.24
    /// The shock ring and the dust of a crit or a block.
    static let strikeRingLife: Double = 0.58
    static let strikeDustLife: Double = 0.65
    /// Shards fly out fast, then fall with weight.
    static let strikeShardOut: Double = 0.37
    static let strikeShardFall: Double = 0.52
    /// The number comes last, stays readable, then floats off.
    static let strikeNumberIn: Double = 0.12
    static let strikeNumberHold: Double = 1.0
    static let strikeNumberOut: Double = 0.4
    /// When the whole effect is over and can be dropped.
    static let strikeImpactLife: Double = 1.5
    /// How hard the table jerks: a hit, a crit, a blocked blow.
    static let strikeKick: Float = 0.22
    static let strikeKickCrit: Float = 0.45
    static let strikeKickBlocked: Float = 0.16
    /// One breath of the light a lasting status throws on a portrait.
    static let statusTintPulse: Double = 1.6
    /// A rune's spirit (`RuneSpiritFX.swift`). A protecting one comes out this long before
    /// the blow; one that struck sticks this long, then goes in this time.
    static let runeRise: Double = 0.22
    static let runeHold: Double = 0.34
    static let runeLeave: Double = 0.22
    /// One that fires as its face lands: from coming to gone.
    static let runeWake: Double = 0.84
    /// Longer than any of them stays, its name included.
    static let runeLife: Double = 1.0
    /// The spirit is seen first, the number comes this much later than after a bare blow.
    static let runeNumberLag: Double = 0.14
    /// Shards thrown back: the first of them reaches the one who struck.
    static let runeSwarm: Double = 0.34
    /// A hero's shout (`HeroCryBubble.swift`): its bubble comes and goes in this time and stays this
    /// long after the last word.
    static let cryFade: Double = 0.12
    static let cryStays: Double = 0.45
    /// The words come one by one in this share of the voice's time, each in a moment.
    static let cryWords: Double = 0.82
    static let cryWordFade: Double = 0.05
    /// How fast a word comes to rest: after a tenth of a second hardly any way is left.
    static let cryWordFall: Double = 26
    /// Reading it takes at least this, with or without a voice: a moment, and so much a letter.
    static let cryRead: Double = 0.4
    static let cryLetter: Double = 0.045
}
