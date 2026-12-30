//
//  HeroCryBubble.swift
//  Hexbound
//
//  A hero's shout on the screen (Art, 2026-12-30). `HeroShouter` picks it, `DiceBattleViewModel.cry`
//  has it said, and here it stands beside his portrait while he says it: the NPCs' own bubble,
//  small, in two rows. His last words he says on his card, before it breaks (`DuelFinaleOverlay`).
//

import SwiftUI
import UIKit

/// What one side is shouting now.
struct HeroCry: Equatable, Identifiable {
    let id = UUID()
    let side: DuelSide
    let line: NPCLine
}

struct HeroCryBubble: View {
    let line: NPCLine
    let tail: NPCBubbleTail
    /// The room there is for the bubble, its panel and all.
    let width: CGFloat

    @State private var typing = NPCTyping(haste: MotionConstants.cryHaste)

    var body: some View {
        NPCSpokenLine(
            line: NPCLine(ShoutRows.broken(line.plain, to: width - 2 * LayoutConstants.npcBubblePadH),
                          spoken: line.spoken, language: line.language),
            typing: typing,
            size: .shout
        )
        .npcBubble(name: nil, tail: tail, isSmall: true)
    }
}

/// His portrait jumps with the words, less and less: whose shout it is is seen at once.
struct HeroCryJolt: ViewModifier {
    /// Nil when he is silent.
    let cry: HeroCry.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let jump: CGFloat = cry == nil || reduceMotion ? 0 : -4
        content.keyframeAnimator(initialValue: CGFloat.zero, trigger: cry) { portrait, y in
            portrait.offset(y: y)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(jump, duration: 0.07)
                CubicKeyframe(0, duration: 0.13)
                CubicKeyframe(jump * 0.8, duration: 0.08)
                CubicKeyframe(0, duration: 0.16)
                CubicKeyframe(jump * 0.65, duration: 0.08)
                CubicKeyframe(0, duration: 0.18)
                CubicKeyframe(jump * 0.45, duration: 0.08)
                CubicKeyframe(0, duration: 0.2)
            }
        }
    }
}

/// A shout in two rows, three when it is long: broken where he takes a breath, if there is such a
/// place, else into even ones. Never in one: the bubble's tail wants its height.
enum ShoutRows {
    /// The face of `NPCSpokenLine`'s shout.
    private static let font = UIFont(name: "Inter-Regular", size: 18) ?? .systemFont(ofSize: 18)
    /// How much wider a row may be for the sake of a breath after it: the last words, the funny ones,
    /// want a row of their own.
    private static let sentence: CGFloat = 46, half: CGFloat = 14
    /// What it costs to leave at a row's end the first word of a sentence («Попрыгай! Что / звенит?»),
    /// or a word of one or two letters («Кошелёк в / другом кармане»).
    private static let orphan: CGFloat = 26, crumb: CGFloat = 50
    /// What the room left empty at the ends of rows costs.
    private static let unevenness: CGFloat = 0.12

    static func broken(_ shout: String, to width: CGFloat) -> String {
        let words = shout.split(separator: " ").map(String.init)
        let widths = words.map { measure($0) }
        let space = measure(" ")
        func room(_ from: Int, _ to: Int) -> CGFloat { widths[from..<to].reduce(0, +) + space * CGFloat(to - from - 1) }
        func ends(_ word: String) -> Bool { word.last.map { "!?.".contains($0) } ?? false }
        /// What a row's end before this word is worth.
        func breath(before next: Int) -> CGFloat {
            let word = words[next - 1]
            guard !ends(word) else { return sentence }
            guard word.last != ",", word.last != ":" else { return half }
            return -(word.count <= 2 ? crumb : 0) - (next == 1 || ends(words[next - 2]) ? orphan : 0)
        }
        var best: (cost: CGFloat, rows: [String])?
        func lay(_ cuts: [Int], left: Int) {
            guard left == 0 else {
                for cut in ((cuts.last ?? 0) + 1)...(words.count - left) { lay(cuts + [cut], left: left - 1) }
                return
            }
            let rows = Array(zip([0] + cuts, cuts + [words.count]))
            let rooms = rows.map { room($0, $1) }
            let widest = rooms.max() ?? 0
            guard widest <= width else { return }
            let empty: CGFloat = rooms.reduce(0) { $0 + widest - $1 }
            let breaths: CGFloat = cuts.reduce(0) { $0 + breath(before: $1) }
            let cost = widest + empty * unevenness - breaths
            if cost < best?.cost ?? .infinity { best = (cost, rows.map { words[$0..<$1].joined(separator: " ") }) }
        }
        for cuts in 1...3 where cuts < words.count {
            lay([], left: cuts)
            if let best { return best.rows.joined(separator: "\n") }
        }
        return shout
    }

    private static func measure(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }
}
