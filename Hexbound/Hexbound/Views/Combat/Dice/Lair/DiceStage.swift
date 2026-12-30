//
//  DiceStage.swift
//  Hexbound
//
//  Where a dice duel is played. `DiceBattleViewModel` runs the round (server
//  events, choices, sounds) and speaks to the stage only through this: the 3D
//  table of the arena (`DiceTableScene`) or a guardian's lair, where the dice
//  are thrown at her feet (`LairScene`). Same rules, same server, another place.
//

import CoreGraphics
import Foundation

@MainActor
protocol DiceStage: AnyObject {
    typealias Slot = DiceBattleViewModel.Slot

    /// The stage is in place; an opening curtain may lift.
    var isStaged: Bool { get }
    /// The enraged boss's second die flies at the player like the first one
    /// (on the table it lunges at the guard die instead).
    var fliesSecondDie: Bool { get }

    // The throw
    func armEarly()
    func restartIdleCount(_ idle: Double)
    func throwNow()
    func prepareFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook) async
    func refreshFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook)
    func throwRound(roll: DiceRollView, auto: Bool, idle: Double) async

    // Focus
    func beginHop(_ slot: Slot)
    func landHop(_ slot: Slot, face: Int) async
    func reroll(_ slot: Slot, face: Int) async
    func setFace(_ slot: Slot, face: Int) async

    /// Where a die lies on screen, in window coordinates: the choice window's dice
    /// start their flight there. nil = nothing to fly from.
    func dieFrame(_ slot: Slot) -> CGRect?

    // The clash. Points are in window coordinates.
    /// Where a strike from `slot` lands; `fallback` is the defender's portrait.
    func aim(_ slot: Slot, fallback: CGPoint) -> CGPoint
    func lunge(from slot: Slot, outcome: String) async
    func raiseGuard(against attacker: Slot, to target: CGPoint) async
    /// Where a die is right now; nil = not on the screen.
    func point(of slot: Slot) -> CGPoint?
    /// `hidesDie`: the spirit of its rune flies in its place.
    func throwStrike(from slot: Slot, to target: CGPoint, hidesDie: Bool) async
    func returnHome(attacker slot: Slot, from target: CGPoint) async
    func strikeStopped(at target: CGPoint)
    func bloodSpray(at target: CGPoint, crit: Bool)
    /// Scars the stage; returns how many teeth it knocked out.
    func boardHit(at target: CGPoint, element: DiceStrikeElement, crit: Bool) -> Int
    func shake(_ amount: Float)
    func hideLabels()
    func pulse(_ slot: Slot)
}

extension DiceStage {
    var fliesSecondDie: Bool { false }
    func dieFrame(_ slot: Slot) -> CGRect? { nil }
    func point(of slot: Slot) -> CGPoint? { nil }
    func aim(_ slot: Slot, fallback: CGPoint) -> CGPoint { fallback }
    func strikeStopped(at target: CGPoint) {}
}

extension DiceTableScene: DiceStage {}
