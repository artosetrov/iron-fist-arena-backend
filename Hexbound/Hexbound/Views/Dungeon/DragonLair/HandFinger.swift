import SwiftUI

// MARK: - The five bones of the hand

/// A finger of the Right Hand, in the order of the lair's lock. Five make the hand that
/// opens Skargath's lair (`backend/src/lib/game/skargath/fingers.ts`; the Book's pages
/// `the-right-hand` and `the-dragons-lair` say who holds which).
enum HandFinger: String, Codable, CaseIterable, Identifiable {
    case pinky, ring, middle, forefinger, thumb

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pinky: tr("Little Finger", "Мизинец")
        case .ring: tr("Ring Finger", "Безымянный")
        case .middle: tr("Middle Finger", "Средний")
        case .forefinger: tr("Forefinger", "Указательный")
        case .thumb: tr("Thumb", "Большой")
        }
    }

    /// How it came to whoever held it.
    func tale(heldByNyxul: Bool) -> String {
        switch self {
        case .pinky: tr("He took it off Edric's ship and carried it ashore. He thought it might remember his name.", "Он снял его с корабля Эдрика и вынес на берег. Думал, палец вспомнит его имя.")
        case .ring: tr("The night shift sent it up with the quota. Magroth counted it as one more hand at work.", "Ночная смена подняла его наверх вместе с нормой. Магрот записал: ещё одна рабочая рука.")
        case .middle: tr("The last man to rent it from Rix walked into the grotto. She knew whose it was. It had dripped on her first.", "Последний, кто взял его у Рикса напрокат, зашёл в грот. Она знала, чей он. На неё с него капнуло первой.")
        case .forefinger: tr("It swallowed the hunter, and the finger with him. The hunter was easier to digest.", "Оно проглотило охотника, и палец с ним. Охотник переварился легче.")
        case .thumb: heldByNyxul
            ? tr("Malachar paid the dark with it, to keep one name to itself.", "Малахар расплатился им с тьмой, чтобы она придержала при себе одно имя.")
            : tr("He held his goblet with it. He would only give it up with his hand.", "Им он держал кубок. Отдаст только вместе с рукой.")
        }
    }

    // MARK: Picture

    /// Where it lies in its own cell of the sheet, in points of a 300-wide cell.
    private var box: CGRect {
        switch self {
        case .pinky: CGRect(x: 24, y: 69, width: 50, height: 93)
        case .ring: CGRect(x: 73, y: 44, width: 49, height: 92)
        case .middle: CGRect(x: 114, y: 24, width: 59, height: 100)
        case .forefinger: CGRect(x: 166, y: 44, width: 67, height: 89)
        case .thumb: CGRect(x: 224, y: 116, width: 60, height: 117)
        }
    }

    private var cell: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }

    /// The lair's own sheet: the palm, the five fingers, the whole hand.
    private static let sheet: CGImage? = Bundle.main
        .path(forResource: "hand", ofType: "webp", inDirectory: SkargathRaid.folder + "/a")
        .flatMap { UIImage(contentsOfFile: $0)?.cgImage }
    static let cellSize = CGSize(width: 300, height: 399)

    private static func cut(_ cell: Int, _ box: CGRect) -> Image? {
        guard let sheet else { return nil }
        let unit = CGFloat(sheet.height) / cellSize.height
        let part = CGRect(x: (CGFloat(cell) * cellSize.width + box.minX) * unit, y: box.minY * unit,
                          width: box.width * unit, height: box.height * unit)
        return sheet.cropping(to: part).map { Image(decorative: $0, scale: 1) }
    }

    /// The finger alone.
    var picture: Image? { Self.cut(cell, box) }
    /// The finger where it stands on the hand.
    var inPlace: Image? { Self.cut(cell, CGRect(origin: .zero, size: Self.cellSize)) }
    static var palm: Image? { cut(0, CGRect(origin: .zero, size: cellSize)) }
}

/// Who holds a finger (`fingers` of `/api/dungeons/list`, `finger` of a world beast).
struct FingerHolder: Decodable, Hashable {
    let finger: HandFinger
    let boss: String
    let dungeonId: String?
    let floor: Int?
    /// Percent, once the first has been taken.
    let chance: Int

    var terms: String { tr("Sure on your first win, then \(chance)%", "С первой победы наверняка, потом \(chance)%") }
}

/// The finger that fell out of a won fight (`bone_won` of `/pvp/match/complete`).
struct FingerWon: Codable, Equatable {
    let finger: HandFinger
    let boss: String
    /// How many of each he has now, in the order of the lock.
    let bones: [Int]

    /// The fingers a hand would have if he put it together now.
    var gathered: [HandFinger] {
        zip(HandFinger.allCases, bones).filter { $0.1 > 0 }.map(\.0)
    }

    var count: Int {
        HandFinger.allCases.firstIndex(of: finger).flatMap { bones.indices.contains($0) ? bones[$0] : nil } ?? 1
    }

    var isWhole: Bool { gathered.count == HandFinger.allCases.count }
}

extension DungeonInfo {
    /// Puts the fingers on the bosses that hold them.
    func withFingers(_ fingers: [FingerHolder]) -> DungeonInfo {
        let own = fingers.filter { $0.dungeonId == id }
        guard !own.isEmpty else { return self }
        var copy = self
        copy.bosses = bosses.map { boss in
            var holder = boss
            holder.finger = own.first { $0.floor == boss.id }
            return holder
        }
        return copy
    }
}

// MARK: - Views

/// One finger, lit blue from inside like everything of the Remembering's.
struct HandFingerImage: View {
    let finger: HandFinger
    let side: CGFloat

    var body: some View {
        Group {
            if let picture = finger.picture {
                picture.resizable().scaledToFit()
            }
        }
        .frame(width: side, height: side)
        .shadow(color: DarkFantasyTheme.info.opacity(0.8), radius: side / 9)
        .accessibilityHidden(true)
    }
}

/// The hand so far: what he has is lit, the rest is a shadow.
private struct GatheredHand: View {
    let lit: Set<HandFinger>
    let isWhole: Bool
    let height: CGFloat

    var body: some View {
        ZStack {
            part(HandFinger.palm, isLit: isWhole)
            ForEach(HandFinger.allCases) { part($0.inPlace, isLit: lit.contains($0)) }
        }
        .frame(width: height * HandFinger.cellSize.width / HandFinger.cellSize.height, height: height)
    }

    @ViewBuilder
    private func part(_ image: Image?, isLit: Bool) -> some View {
        if let image {
            image.resizable()
                .saturation(isLit ? 1 : 0)
                .brightness(isLit ? 0 : -0.5)
                .opacity(isLit ? 1 : 0.55)
                .shadow(color: DarkFantasyTheme.info.opacity(isLit ? 0.8 : 0), radius: 10)
        }
    }
}

/// The finger falls out of its holder (Art, 2026-12-28: the bones lie with the bosses): it
/// rises out of the dark, goes to its place on the hand, and says whose it was and how many
/// are left. Shown over the end of the fight, like `NestDropView`; one button leads on.
struct FingerDropView: View {
    let won: FingerWon
    let onDone: () -> Void

    private enum Beat: Int { case dark, rise, hand, card }

    @State private var beat = Beat.dark
    /// One answer.
    @State private var isAnswered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 2 * LayoutConstants.screenPadding, 400)
            ZStack {
                DarkFantasyTheme.bgAbyss.opacity(beat == .dark ? 0 : 0.93)
                    .ignoresSafeArea()

                if beat == .rise {
                    RadialGradient(colors: [DarkFantasyTheme.info.opacity(0.7), DarkFantasyTheme.info.opacity(0)],
                                   center: .center, startRadius: 0, endRadius: width * 0.5)
                        .frame(width: width, height: width)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                    HandFingerImage(finger: won.finger, side: width * 0.55)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                }

                if beat.rawValue >= Beat.hand.rawValue {
                    VStack(spacing: LayoutConstants.spaceLG) {
                        DiceForgedRibbon(text: won.isWhole ? tr("THE HAND IS WHOLE", "РУКА ЦЕЛА") : tr("A BONE OF THE HAND", "КОСТЬ РУКИ"))
                        GatheredHand(lit: Set(won.gathered), isWhole: won.isWhole, height: min(geo.size.height * 0.32, 270))
                            .accessibilityElement()
                            .accessibilityLabel("The hand: \(won.gathered.count) of 5 fingers")
                        if beat == .card {
                            story
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .contentShape(Rectangle())
        // Nothing under it can be pressed; a tap hurries the show.
        .onTapGesture { if beat != .card { withAnimation(.easeOut(duration: 0.2)) { beat = .card } } }
        .task { await play() }
        .accessibilityAddTraits(.isModal)
    }

    private var story: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            ForgedTag(text: tr("TAKEN FROM \(won.boss.uppercased())", "ВЗЯТО У: \(won.boss.uppercased())"), ink: DarkFantasyTheme.info, dot: DarkFantasyTheme.info)
            Text(won.finger.title)
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Text(won.finger.tale(heldByNyxul: won.boss.hasPrefix("Nyxul")))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            Text(tally)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Button(tr("Take It", "Забрать")) {
                guard !isAnswered else { return }
                isAnswered = true
                onDone()
            }
            .buttonStyle(.primary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(LayoutConstants.spaceLG)
        .frame(maxWidth: 400)
        .background(ForgedPanel())
    }

    private var tally: String {
        let held = won.count > 1 ? tr("You hold \(won.count) of these. ", "Таких у тебя: \(won.count). ") : ""
        return held + (won.isWhole
            ? tr("All five. Take them to the Dragon's Lair.", "Все пять. Неси их в Логово дракона.")
            : tr("\(won.gathered.count) of 5. The whole hand opens the Dragon's Lair.", "\(won.gathered.count) из 5. Целая рука открывает Логово дракона."))
    }

    private func play() async {
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.3)) { beat = .card }
            return
        }
        await step(.rise, after: 0.05, .spring(duration: 0.6, bounce: 0.25))
        SFXManager.shared.play(.finaleBurst)
        await step(.hand, after: 1.4, .easeOut(duration: 0.3))
        guard !Task.isCancelled, beat == .hand else { return }
        SFXManager.shared.play(.diceHit)
        HapticManager.heavy()
        await step(.card, after: 0.7, .easeOut(duration: 0.25))
    }

    /// The next beat, unless a tap has jumped to the end.
    private func step(_ next: Beat, after seconds: Double, _ animation: Animation) async {
        try? await Task.sleep(for: .seconds(seconds))
        guard !Task.isCancelled, beat.rawValue < next.rawValue else { return }
        withAnimation(animation) { beat = next }
    }
}
