import SwiftUI

// MARK: - One way to speak (2026-12-27)
//
// Art: "the NPCs' answers have to be typed in a bubble everywhere, so that it is alive and
// clear … bring them all to one standard" (canvas "Hexbound: как говорят NPC"). Whoever says
// something in the game says it here: `NPCSpokenLine` in `.npcBubble(...)`. Four uses:
//
//   talk    a resident or a keeper, waist-up over his words (`NPCTalkPanel`)
//   remark  a host in his own scene, a line beside his head (`NPCRemark`)
//   hint    a coach with one button (`NPCGuideWidget`)
//   shout   a hero in the middle of a duel (`HeroCryBubble`)
//
// Do not put an NPC's words on a screen in any other way.

// MARK: - A line

/// Something an NPC says, once. A new `turn` types the same words again.
struct NPCLine: Hashable {
    let text: AttributedString
    /// What the voice is asked for, in English: `NPCVoice` files a recording under it.
    let spoken: [String]
    var language: GameLanguage = .en
    var turn = 0
    /// Names a line whose words change while it stands (a running clock): it is typed once.
    var key: String?

    var plain: String { String(text.characters) }

    /// Which line this is, for the typing.
    struct ID: Hashable {
        let words: String
        let turn: Int
    }

    var id: ID { ID(words: key ?? plain, turn: turn) }
}

extension NPCLine {
    /// Words that are said as they are written.
    init(_ words: String, turn: Int = 0) {
        self.init(text: AttributedString(words), spoken: [words], turn: turn)
    }

    /// A line of the game in its language; the voice is filed under the English one.
    static func said(_ english: String, in language: GameLanguage) -> NPCLine {
        NPCLine(language.city(english), spoken: [english], language: language)
    }

    /// Words the voice says differently (figures it leaves out), or in another language.
    init(_ words: String, spoken: [String], language: GameLanguage = .en, turn: Int = 0) {
        self.init(text: AttributedString(words), spoken: spoken, language: language, turn: turn)
    }
}

// MARK: - The typing

/// How far a line has been typed. Whoever shows the line owns one: `isBusy` holds back what
/// may only be pressed when the NPC has finished, `finish` is a tap that does not wait.
@MainActor
@Observable
final class NPCTyping {
    private(set) var line: NPCLine.ID?
    private(set) var count = 0
    /// The line that stands whole.
    private(set) var finished: NPCLine.ID?
    /// The share of the voice's time the letters take: a shout stands whole long before it is over.
    private let haste: Double

    init(haste: Double = 1) { self.haste = haste }

    /// True from the moment a new line is asked for, before its first letter.
    func isBusy(with line: NPCLine) -> Bool { finished != line.id }

    func finish(_ line: NPCLine) {
        self.line = line.id
        count = line.text.characters.count
        finished = line.id
    }

    /// Letter by letter in the time of the recording, if one is being played; at a brisk pace
    /// without a voice. Cancelled with the view that shows the line.
    func type(_ line: NPCLine, atOnce: Bool) async {
        // Back on the screen: what has been said stays said.
        guard finished != line.id else { return }
        guard !atOnce else { return finish(line) }
        let id = line.id
        self.line = id
        count = 0
        // The voice is asked for by the same tap or the same appearance: let it start.
        try? await Task.sleep(for: .milliseconds(20))
        let seconds = await NPCVoice.shared.seconds(ofPlaying: line.spoken, in: line.language)
        let letters = Array(line.text.characters)
        let unit = Self.unit(for: letters, seconds: seconds.map { $0 * haste })
        let clock = ContinuousClock()
        let start = clock.now
        var due = 0.0
        for (index, letter) in letters.enumerated() {
            guard !Task.isCancelled, self.line == id, finished != id else { return }
            count = index + 1
            due += Self.weight(of: letter) * unit
            try? await clock.sleep(until: start.advanced(by: .seconds(due)))
        }
        guard !Task.isCancelled, self.line == id else { return }
        finished = id
    }

    // MARK: Pace

    /// A letter without a voice, seconds.
    private static let letter = 0.03

    // `Swift.Character`: the game has a `Character` of its own.
    /// A breath after a comma, a longer one after a sentence.
    private static func weight(of letter: Swift.Character) -> Double {
        switch letter {
        case ".", "!", "?", "…": 7
        case ",", ":", ";", "—": 4
        default: 1
        }
    }

    /// The words are there a moment before the voice ends, never behind it.
    private static func unit(for letters: [Swift.Character], seconds: Double?) -> Double {
        guard let seconds, !letters.isEmpty else { return letter }
        let total = letters.reduce(0) { $0 + weight(of: $1) }
        return min(0.09, max(0.015, seconds * 0.94 / total))
    }
}

/// The letters. The line takes its whole room from the first one, so nothing around it jumps.
struct NPCSpokenLine: View {
    /// `note` is for a screen with no room to spare (the Gate of Trials). A `shout` comes broken into
    /// rows (`HeroCryBubble`) and takes their room; the others fill their bubble and wrap in it.
    enum Size { case talk, remark, note, shout }

    let line: NPCLine
    let typing: NPCTyping
    var size: Size = .talk
    /// The narrator speaks of somebody: slanted and paler.
    var isNarrated = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if size == .shout {
                letters.fixedSize()
            } else {
                letters
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityLabel(line.plain)
        .task(id: line.id) {
            await typing.type(line, atOnce: reduceMotion || UIAccessibility.isVoiceOverRunning)
        }
    }

    private var letters: some View {
        Text(words)
            .font(font)
            .foregroundStyle(isNarrated ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.medallionParchment)
            .lineSpacing(LayoutConstants.space2XS)
            .multilineTextAlignment(.leading)
    }

    private var font: Font {
        switch (size, isNarrated) {
        case (.talk, false): DarkFantasyTheme.npcTalk
        case (.talk, true): DarkFantasyTheme.npcNarration
        case (.remark, _): DarkFantasyTheme.npcRemark
        case (.note, _), (.shout, _): DarkFantasyTheme.npcNote
        }
    }

    /// What is not said yet is there, but clear.
    private var words: AttributedString {
        var words = line.text
        let id = line.id
        guard typing.finished != id else { return words }
        let shown = typing.line == id ? typing.count : 0
        guard shown < words.characters.count else { return words }
        let cut = words.index(words.startIndex, offsetByCharacters: shown)
        words[cut..<words.endIndex].foregroundColor = Color.clear
        return words
    }
}

// MARK: - The bubble

/// Where the bubble points at whoever speaks: the edge, and how far along it, from the
/// leading end or from the bottom (`upperLeading`: from the top); `bottomMiddle` is its own middle.
enum NPCBubbleTail: Equatable {
    case none, bottomMiddle
    case top(CGFloat), bottom(CGFloat), leading(CGFloat), trailing(CGFloat), upperLeading(CGFloat)
}

/// Which tip or step a speaking NPC is on: rivets on the bubble's bottom edge.
struct NPCFrameSteps: Equatable {
    let index: Int
    let count: Int
    /// For VoiceOver: "Tip 2 of 4", "Step 1 of 3".
    var noun: String = "Step"
}

extension View {
    /// The one bubble: the kit's small panel, a tail cut from the same rail (`npc-bubble-tail`)
    /// and the speaker's name on the gold tab across its top edge. It pads its content, and
    /// leaves the half of the tab and the tail that stand out of it to the caller.
    func npcBubble(
        name: String?,
        tail: NPCBubbleTail = .none,
        nameEdge: HorizontalAlignment = .trailing,
        steps: NPCFrameSteps? = nil,
        isSmall: Bool = false,
        onClose: (() -> Void)? = nil
    ) -> some View {
        modifier(NPCBubble(name: name, tail: tail, nameEdge: nameEdge, steps: steps, isSmall: isSmall, onClose: onClose))
    }
}

private struct NPCBubble: ViewModifier {
    let name: String?
    let tail: NPCBubbleTail
    let nameEdge: HorizontalAlignment
    let steps: NPCFrameSteps?
    /// For two rows of small words: less air round them, a smaller tail.
    let isSmall: Bool
    let onClose: (() -> Void)?

    private var showsSteps: Bool { (steps?.count ?? 0) > 1 }
    private var pad: CGFloat { isSmall ? LayoutConstants.npcBubblePadSmall : LayoutConstants.npcBubblePad }

    func body(content: Content) -> some View {
        content
            .padding(.top, name == nil ? pad : LayoutConstants.npcBubblePadNamed)
            .padding(.horizontal, LayoutConstants.npcBubblePadH)
            .padding(.bottom, showsSteps ? LayoutConstants.npcBubblePadNamed : pad)
            .background { ForgedPanel(small: true) }
            .overlay(alignment: tailAlignment) { tailPiece }
            .overlay(alignment: Alignment(horizontal: nameEdge, vertical: .top)) { plate }
            .overlay(alignment: .topTrailing) { closeStud }
            .overlay(alignment: .bottom) { rivets }
            .compositingGroup()
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 10, y: 6)
    }

    // MARK: Tail

    private var tailAlignment: Alignment {
        switch tail {
        case .none, .top, .upperLeading: .topLeading
        case .bottom, .leading: .bottomLeading
        case .bottomMiddle: .bottom
        case .trailing: .bottomTrailing
        }
    }

    /// Its open foot lies over the panel's rail and hides it.
    @ViewBuilder
    private var tailPiece: some View {
        let out = LayoutConstants.npcBubbleTailOut * tailScale
        switch tail {
        case .none: EmptyView()
        case .top(let along): tailArt(turned: 0).offset(x: along, y: -out)
        case .bottom(let along): tailArt(turned: 180).offset(x: along, y: out)
        case .bottomMiddle: tailArt(turned: 180).offset(y: out)
        case .leading(let along): tailArt(turned: -90).offset(x: -out, y: -along)
        case .upperLeading(let along): tailArt(turned: -90).offset(x: -out, y: along)
        case .trailing(let along): tailArt(turned: 90).offset(x: out, y: -along)
        }
    }

    private var tailScale: CGFloat { isSmall ? LayoutConstants.npcBubbleTailSmall : 1 }

    private func tailArt(turned degrees: Double) -> some View {
        let size = CGSize(width: LayoutConstants.npcBubbleTail.width * tailScale,
                          height: LayoutConstants.npcBubbleTail.height * tailScale)
        let isSide = abs(degrees) == 90
        return Image("npc-bubble-tail")
            .resizable()
            .interpolation(.high)
            .frame(width: size.width, height: size.height)
            .rotationEffect(.degrees(degrees))
            .frame(width: isSide ? size.height : size.width, height: isSide ? size.width : size.height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Name

    @ViewBuilder
    private var plate: some View {
        if let name {
            NPCNamePlate(name: name)
                .padding(.leading, LayoutConstants.spaceMS)
                // Clear of the close stud.
                .padding(.trailing, onClose == nil ? LayoutConstants.spaceMS : LayoutConstants.touchMin)
                .offset(y: -LayoutConstants.npcNamePlateHeight / 2)
        }
    }

    // MARK: Close

    @ViewBuilder
    private var closeStud: some View {
        if let onClose {
            Button(action: onClose) {
                GameGlyph("xmark")
            }
            .buttonStyle(.closeButton)
            .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
            .contentShape(Rectangle())
            .accessibilityLabel("Dismiss guide")
        }
    }

    // MARK: Steps

    @ViewBuilder
    private var rivets: some View {
        if let steps, showsSteps {
            NPCStepRivets(lit: steps.index + 1, count: steps.count)
                .padding(.bottom, LayoutConstants.spaceMS)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(steps.noun) \(steps.index + 1) of \(steps.count)")
        }
    }
}

/// The speaker's name on the painted gold tab. Never shrunk: the tab is as wide as its name.
struct NPCNamePlate: View {
    let name: String

    /// Pirata One has no Cyrillic.
    private var isCyrillic: Bool { name.unicodeScalars.contains { (0x400...0x4FF).contains($0.value) } }

    var body: some View {
        Text(name)
            .font(isCyrillic ? DarkFantasyTheme.npcNameCyrillic : DarkFantasyTheme.cardTitle)
            .foregroundStyle(DarkFantasyTheme.textOnGold)
            .lineLimit(1)
            .fixedSize()
            // Clear of the tab's rivets.
            .padding(.horizontal, 26)
            .frame(height: LayoutConstants.npcNamePlateHeight)
            .background {
                Image("guide-nametab")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: 30, bottom: 0, trailing: 30), resizingMode: .stretch)
                    .accessibilityHidden(true)
            }
    }
}

/// How much of a tale is told, or which step this is.
struct NPCStepRivets: View {
    let lit: Int
    let count: Int

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle()
                    .fill(index < lit ? DarkFantasyTheme.goldBright : DarkFantasyTheme.npcRivetDark)
                    .overlay(Rectangle().strokeBorder(DarkFantasyTheme.npcFrameBronze, lineWidth: 1))
                    .frame(width: 9, height: 9)
                    .rotationEffect(.degrees(45))
            }
        }
    }
}

// MARK: - A remark

/// A host's line in his own scene: the bubble beside his head. The caller has the voice, the
/// width and what a tap on the host does; a tap on the bubble only finishes the typing, and
/// then `onTap`, if there is anything after it.
struct NPCRemark: View {
    let name: String?
    let line: NPCLine
    var tail: NPCBubbleTail = .none
    var nameEdge: HorizontalAlignment = .leading
    var onTap: (() -> Void)?

    @State private var typing = NPCTyping()

    var body: some View {
        NPCSpokenLine(line: line, typing: typing, size: .remark)
            .npcBubble(name: name, tail: tail, nameEdge: nameEdge)
            .contentShape(Rectangle())
            .onTapGesture {
                if typing.isBusy(with: line) {
                    typing.finish(line)
                } else {
                    onTap?()
                }
            }
            // Room for the half of the name that stands out.
            .padding(.top, name == nil ? 0 : LayoutConstants.npcNamePlateHeight / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([name, line.plain].compactMap { $0 }.joined(separator: ": "))
    }
}

// MARK: - Names

extension NPCSpeaker {
    /// The speaker whose portrait this asset is (`npc-merchant`).
    init?(assetName: String) {
        guard assetName.hasPrefix("npc-") else { return nil }
        self.init(rawValue: String(assetName.dropFirst(4)))
    }

    /// One person, one name, on every plate. The hint catalogue calls the same people by
    /// their trade ("Arena Master"): the voices are filed under it.
    var name: String {
        switch self {
        case .tavern: "Grotmund"
        case .arena: "Kazzar"
        case .merchant: "Snirk"
        case .scavenger: "Rix"
        case .mine: "Thorgul"
        case .chronicler: "Velmor"
        case .sage: "Old Umber"
        case .herald: "The Herald"
        case .finch: "Finch"
        case .fortuna: "Fortuna"
        case .dungeon: "Gretta"
        case .smith: "Hargrim"
        case .healer: "The Healer"
        case .medic: "Field Medic"
        }
    }
}
