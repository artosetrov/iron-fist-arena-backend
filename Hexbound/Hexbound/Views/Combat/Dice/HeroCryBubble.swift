//
//  HeroCryBubble.swift
//  Hexbound
//
//  A hero's shout on the screen (Art, 2026-12-30). `HeroShouter` picks it, `DiceBattleViewModel.cry`
//  has it said, and here it stands beside his portrait while he says it: the NPCs' panel, small, and
//  his words in capitals, hammered into it one by one with the voice, the last of them in blood.
//  Whatever is his shakes as loud as he is (`VoiceTrack`): each word, the panel, his portrait. The
//  blow leaves blood on the panel's corner, unless the guard has held.
//  His last words he says on his card, before it breaks (`DuelFinaleOverlay`).
//
//  The first bubble typed its words quietly like an NPC's, and Art turned it down with the lines it
//  held: "boring, too positive, too soft, it has to be more brutal". Of this one: "cool".
//

import SwiftUI
import UIKit

/// What one side is shouting now.
struct HeroCry: Equatable, Identifiable {
    /// The blood on the bubble: a crit leaves more of it.
    enum Stain { case hit, crit }

    let id = UUID()
    let side: DuelSide
    let line: NPCLine
    let stain: Stain?
    /// How loud he is, from `began` on.
    let track: VoiceTrack
    let began = Date()

    /// `track` is nil when the line has no recording.
    init(side: DuelSide, line: NPCLine, stain: Stain?, track: VoiceTrack?, silence: Double) {
        self.side = side
        self.line = line
        self.stain = stain
        self.track = track ?? VoiceTrack(silently: Self.words(of: line), seconds: silence)
    }

    static func == (one: HeroCry, other: HeroCry) -> Bool { one.id == other.id }

    var words: [String] { Self.words(of: line) }

    private static func words(of line: NPCLine) -> [String] {
        line.plain.uppercased().split(separator: " ").map(String.init)
    }
}

struct HeroCryBubble: View {
    let cry: HeroCry
    let tail: NPCBubbleTail
    /// The room there is for the bubble, its panel and all.
    let width: CGFloat

    var body: some View {
        ShoutWords(cry: cry, page: ShoutPage(cry.words, width: width - 2 * LayoutConstants.cryPadH))
            .padding(.horizontal, LayoutConstants.cryPadH)
            .padding(.vertical, LayoutConstants.cryPadV)
            // The words are drawn anew with every frame, the panel and its shadow only once.
            .background(alignment: cry.side == .enemy && tail != .bottomMiddle ? .bottomTrailing : .topTrailing) { stain }
            .background { Color.clear.npcBubble(name: nil, tail: tail, tailScale: LayoutConstants.cryTail) }
            .modifier(CryShake(cry: cry, reach: LayoutConstants.cryShake))
    }

    /// Over the corner that has nothing to read beside it: his under the bar with the numbers, yours
    /// over your name.
    @ViewBuilder
    private var stain: some View {
        if let stain = cry.stain {
            let size = stain == .crit ? LayoutConstants.cryStainCrit : LayoutConstants.cryStain
            let isLow = cry.side == .enemy && tail != .bottomMiddle
            let kind = cry.words.joined().unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
            Image(decorative: DiceStrikeElement.blood.markAsset(kind))
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .rotationEffect(.degrees(CryNoise.value(kind) * 137))
                .opacity(0.92)
                .offset(x: size * 0.48, y: size * (isLow ? 0.58 : -0.48))
        }
    }
}

// MARK: - The words

/// Each comes down into its place as it is said.
private struct ShoutWords: View {
    let cry: HeroCry
    let page: ShoutPage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A Canvas cuts at its edge: room for the words' way down and their shaking.
    private static let bleed: CGFloat = 10

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            // All of them are said long ago.
            let time = reduceMotion ? Double.infinity : context.date.timeIntervalSince(cry.began)
            Canvas { canvas, size in
                draw(on: canvas, in: size, at: time)
            }
        }
        .frame(width: page.size.width + 2 * Self.bleed, height: page.size.height + 2 * Self.bleed)
        .padding(-Self.bleed)
    }

    private func draw(on canvas: GraphicsContext, in size: CGSize, at time: Double) {
        let reach = LayoutConstants.cryShakeWord * cry.track.level(at: time)
        for (index, word) in page.words.enumerated() {
            let age = time - word.due * cry.track.seconds * MotionConstants.cryWords
            guard age >= 0 else { return }
            var canvas = canvas
            canvas.opacity = min(1, age / MotionConstants.cryWordFade)
            // Where the blood lies under them.
            canvas.addFilter(.shadow(color: DarkFantasyTheme.bgAbyss, radius: 2))
            let ink = word.isLast ? DarkFantasyTheme.heroShoutBlood : DarkFantasyTheme.heroShoutBone
            let text = canvas.resolve(Text(word.text).font(DarkFantasyTheme.heroShout).foregroundColor(ink))
            let shake = CryNoise.shake(at: time, of: index + 1)
            let above = LayoutConstants.cryDrop * exp(-age * MotionConstants.cryWordFall)
            let x = Self.bleed + word.x + shake.width * reach
            let y = Self.bleed + word.foot - text.firstBaseline(in: size) - above + shake.height * reach
            canvas.draw(text, at: CGPoint(x: x, y: y), anchor: .topLeading)
        }
    }
}

/// A shout laid out: where each word stands, and when it comes.
struct ShoutPage {
    struct Word {
        let text: String
        let x: CGFloat
        /// The foot of its row.
        let foot: CGFloat
        /// As a share of the time the words take.
        let due: Double
        /// It belongs to the last cry, or is the last word of the only one.
        let isLast: Bool
    }

    let words: [Word]
    let size: CGSize

    init(_ words: [String], width: CGFloat) {
        let rows = ShoutRows.rows(of: words, within: width)
        let dues = Self.dues(of: words)
        let last = words.dropLast().lastIndex { ShoutRows.ends($0) }.map { $0 + 1 } ?? words.count - 1
        var placed: [Word] = [], widest: CGFloat = 0
        for (row, range) in rows.enumerated() {
            var x: CGFloat = 0
            for index in range {
                placed.append(Word(text: words[index], x: x, foot: LayoutConstants.cryRise + CGFloat(row) * LayoutConstants.cryRow,
                                   due: dues[index], isLast: index >= last))
                x += ShoutRows.measure(words[index])
                widest = max(widest, x)
                x += ShoutRows.space
            }
        }
        self.words = placed
        // Capitals stand on their feet: the last row needs nothing under it.
        size = CGSize(width: widest, height: CGFloat(rows.count) * LayoutConstants.cryRow - 3)
    }

    /// When each word begins, 0…1: as long as it is, and a breath after each cry.
    static func dues(of words: [String]) -> [Double] {
        let weights = words.map { Double($0.count + (ShoutRows.ends($0) ? 4 : 0)) }
        let whole = max(1, weights.reduce(0, +))
        var sum = 0.0
        return weights.map { weight in
            defer { sum += weight }
            return sum / whole
        }
    }
}

extension VoiceTrack {
    /// Nobody is heard: every word is a blow that dies away.
    init(silently words: [String], seconds: Double) {
        let dues = ShoutPage.dues(of: words).map { $0 * MotionConstants.cryWords * seconds }
        let levels = (0..<max(2, Int(seconds * Self.rate))).map { step -> Double in
            let time = Double(step) / Self.rate
            guard time < seconds * 0.92, let word = dues.lastIndex(where: { $0 <= time }) else { return 0 }
            return exp(-(time - dues[word]) * 4)
        }
        self.init(seconds: seconds, levels: levels)
    }
}

/// A shout in two rows (three, if one were ever too long for that): broken after a cry, if there is
/// more than one, else where he takes a breath, else into even ones. Never in one: the bubble's tail
/// wants its height.
enum ShoutRows {
    private static let font = UIFont(name: DarkFantasyTheme.heroShoutFace, size: DarkFantasyTheme.heroShoutSize)
        ?? .systemFont(ofSize: DarkFantasyTheme.heroShoutSize)
    /// How much wider a row may be for the sake of what it ends with: a whole cry, or half of one. The
    /// last cry, the worst one, wants a row of its own.
    private static let sentence: CGFloat = 90, half: CGFloat = 14
    /// What it costs to leave at a row's end the first word of a sentence («Не подыхай! Живое / вкуснее!»),
    /// or a word of one or two letters («Жду тебя внизу! С / ножом!»).
    private static let orphan: CGFloat = 26, crumb: CGFloat = 50
    /// What the room left empty at the ends of rows costs.
    private static let unevenness: CGFloat = 0.12

    static let space = measure(" ")

    static func measure(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    static func ends(_ word: String) -> Bool { word.last.map { "!?.".contains($0) } ?? false }

    /// Which words stand in which row.
    static func rows(of words: [String], within width: CGFloat) -> [Range<Int>] {
        let widths = words.map { measure($0) }
        func room(_ row: Range<Int>) -> CGFloat { widths[row].reduce(0, +) + space * CGFloat(row.count - 1) }
        /// What a row's end before this word is worth.
        func breath(before next: Int) -> CGFloat {
            let word = words[next - 1]
            guard !ends(word) else { return sentence }
            guard word.last != ",", word.last != ":" else { return half }
            return -(word.count <= 2 ? crumb : 0) - (next == 1 || ends(words[next - 2]) ? orphan : 0)
        }
        var best: (cost: CGFloat, rows: [Range<Int>])?
        func lay(_ cuts: [Int], left: Int) {
            guard left == 0 else {
                for cut in ((cuts.last ?? 0) + 1)...(words.count - left) { lay(cuts + [cut], left: left - 1) }
                return
            }
            let rows = zip([0] + cuts, cuts + [words.count]).map { $0..<$1 }
            let rooms = rows.map { room($0) }
            let widest = rooms.max() ?? 0
            guard widest <= width else { return }
            let empty: CGFloat = rooms.reduce(0) { $0 + widest - $1 }
            let breaths: CGFloat = cuts.reduce(0) { $0 + breath(before: $1) }
            let cost = widest + empty * unevenness - breaths
            if cost < best?.cost ?? .infinity { best = (cost, rows) }
        }
        for cuts in 1...3 where cuts < words.count {
            lay([], left: cuts)
            if let best { return best.rows }
        }
        return [0..<words.count]
    }
}

// MARK: - The shaking

/// Whoever shouts shakes with it, as loud as he is and no longer: his bubble, his portrait.
struct CryShake: ViewModifier {
    /// Nil when he is silent.
    let cry: HeroCry?
    /// From end to end at his loudest.
    let reach: CGFloat
    /// Where he throws himself with it.
    var lunge: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: cry == nil || reduceMotion)) { context in
            content.offset(reduceMotion ? .zero : Self.offset(of: cry, at: context.date, reach: reach, lunge: lunge))
        }
    }

    static func offset(of cry: HeroCry?, at now: Date, reach: CGFloat, lunge: CGFloat = 0) -> CGSize {
        guard let cry else { return .zero }
        let time = now.timeIntervalSince(cry.began), loud = cry.track.level(at: time)
        let shake = CryNoise.shake(at: time, of: lunge == 0 ? 0 : 99)
        return CGSize(width: shake.width * reach * loud, height: (shake.height * reach + lunge) * loud)
    }
}

/// The same trembling every time: thirty jumps a second.
private enum CryNoise {
    /// 0…1.
    static func value(_ seed: Int) -> Double {
        let wave = sin(Double(seed) * 12.9898 + 4.1414) * 43758.5453
        return wave - wave.rounded(.down)
    }

    /// -0.5…0.5 both ways.
    static func shake(at time: Double, of whom: Int) -> CGSize {
        guard time.isFinite else { return .zero }
        let seed = Int(time * 30) * 7 + whom * 131
        return CGSize(width: value(seed) - 0.5, height: value(seed + 3) - 0.5)
    }
}
