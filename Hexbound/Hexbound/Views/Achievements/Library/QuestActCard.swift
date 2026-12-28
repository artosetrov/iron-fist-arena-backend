import SwiftUI

// MARK: - The title card of an act

/// The painting comes slowly nearer, the name falls on it, the act's question is asked. A tap
/// lets the reader in. Reduce Motion: everything stands there at once.
struct QuestActCard: View {
    let act: QuestAct
    let language: GameLanguage
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isNear = false
    /// How much of the card has come: the act, its name, the question, the way in.
    @State private var step = 0

    /// The last word stands on a line of its own when the name is long.
    private var lines: [String] {
        let name = act.name(language)
        guard name.count > 9, let gap = name.lastIndex(of: " ") else { return [name] }
        return [String(name[..<gap]), String(name[name.index(after: gap)...])]
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                DarkFantasyTheme.loreNight
                Image(act.painting)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .scaleEffect(isNear ? 1.2 : 1.02, anchor: UnitPoint(x: act.focus.x, y: act.focus.y))
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.loreNight.opacity(0.9), location: 0),
                    .init(color: DarkFantasyTheme.loreNight.opacity(0.65), location: 0.24),
                    .init(color: .clear, location: 0.46), .init(color: .clear, location: 0.84),
                    .init(color: DarkFantasyTheme.loreNight.opacity(0.85), location: 1),
                ], startPoint: .top, endPoint: .bottom)
                if !reduceMotion { QuestDrift(kind: act.drift) }
                words
                    .padding(.top, proxy.size.height * 0.085)
                    .padding(.bottom, max(proxy.safeAreaInsets.bottom, LayoutConstants.spaceLG))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture {
                guard step > 1 else { return }
                HapticManager.light()
                onDone()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([act.number(language), act.name(language), act.question(language)].joined(separator: ". "))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onDone() }
        .task { await play() }
    }

    private var words: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(act.number(language))
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.loreGold)
                .opacity(step > 0 ? 1 : 0)
            VStack(spacing: -4) {
                ForEach(lines, id: \.self) { line in
                    Text(line)
                        .font(language.questActFont)
                        .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .shadow(color: DarkFantasyTheme.loreRubric, radius: 0, y: 3)
                        .shadow(color: DarkFantasyTheme.loreNight, radius: 14)
                }
            }
            .scaleEffect(step > 1 ? 1 : 2.1)
            .opacity(step > 1 ? 1 : 0)
            Text(act.question(language))
                .font(language.italicFont)
                .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                .shadow(color: DarkFantasyTheme.loreNight, radius: 4, y: 1)
                .opacity(step > 2 ? 1 : 0)
            Spacer(minLength: 0)
            Text(language("Go On", "Дальше"))
                .font(language.rowFont)
                .foregroundStyle(DarkFantasyTheme.loreGold)
                .shadow(color: DarkFantasyTheme.loreNight, radius: 3, y: 1)
                .opacity(step > 3 ? 1 : 0)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, LayoutConstants.spaceLG)
    }

    private func play() async {
        guard !reduceMotion else {
            step = 4
            return
        }
        withAnimation(.timingCurve(0.2, 0.5, 0.4, 1, duration: 14)) { isNear = true }
        // When each part comes, from the start, and how fast.
        for (index, part) in [(0.5, 0.6), (0.4, 0.42), (1.0, 1.0), (1.1, 1.0)].enumerated() {
            try? await Task.sleep(for: .seconds(part.0))
            guard !Task.isCancelled else { return }
            withAnimation(index == 1 ? .easeIn(duration: part.1) : .easeOut(duration: part.1)) { step = index + 1 }
        }
    }
}

/// Embers, ash or snow over the painting.
private struct QuestDrift: View {
    let kind: QuestAct.Drift

    private struct Mote {
        let x = Double.random(in: 0...1)
        let y = Double.random(in: 0...1)
        let radius = Double.random(in: 0.7...2.3)
        let speed = Double.random(in: 0.02...0.07)
        let phase = Double.random(in: 0...6.28)
    }

    @State private var motes = (0..<44).map { _ in Mote() }

    private var ink: Color {
        switch kind {
        case .ember: DarkFantasyTheme.loreCandle
        case .blueEmber: DarkFantasyTheme.info
        case .ash: DarkFantasyTheme.loreWeb.opacity(0.6)
        case .snow: DarkFantasyTheme.hpFrostTint
        }
    }

    var body: some View {
        let isRising = kind == .ember || kind == .blueEmber
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for mote in motes {
                    let way = (mote.y + t * mote.speed).truncatingRemainder(dividingBy: 1)
                    let y = (isRising ? 1 - way : way) * size.height
                    let x = mote.x * size.width + sin(t * 1.1 + mote.phase) * 9
                    canvas.opacity = isRising ? 0.35 + 0.45 * pow(sin(t * 5 + mote.phase), 2) : 0.55
                    canvas.fill(Path(ellipseIn: CGRect(x: x, y: y, width: mote.radius * 2, height: mote.radius * 2)), with: .color(ink))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - The end of act I

/// The well under the tavern: the hero asks, somebody answers from below.
struct QuestTurn: View {
    let said: Int
    let stage: LoreStage
    let language: GameLanguage

    var body: some View {
        ZStack(alignment: .top) {
            DarkFantasyTheme.loreNight
            Image("quest-well")
                .resizable()
                .scaledToFill()
                .frame(width: stage.size.width, height: stage.size.height)
                .clipped()
            LinearGradient(colors: [DarkFantasyTheme.loreNight.opacity(0.75), .clear], startPoint: .top, endPoint: .center)
            VStack(spacing: LayoutConstants.spaceMD) {
                ForEach(Array(QuestAct.turn.prefix(said).enumerated()), id: \.offset) { _, line in
                    Text(line(language))
                        .font(language.sectionFont)
                        .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                        .shadow(color: DarkFantasyTheme.loreNight, radius: 6, y: 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 310)
            .padding(.top, stage.size.height * 0.2)
        }
        .frame(width: stage.size.width, height: stage.size.height)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
