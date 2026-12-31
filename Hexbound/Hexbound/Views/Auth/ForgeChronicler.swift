import SwiftUI

/// The Chronicler checks the hero's name in his ledger (2026-12-17, Art: "кастомная
/// анимация проверки имени, чтобы там был наш NPC и он проверял").
///
/// While the server is asked (`.checking`) he reads, finger on the page, and the
/// ledger's names run past. Free: he grins, the name is written in ink and sealed.
/// Taken or not allowed: he refuses, the name is struck through in red, and the
/// name panel offers other names. Poses: `npc-chronicler` (waiting) and
/// `npc-chronicler-check / -yes / -no` (edits of the approved NPC, built by
/// `scripts/forge-scenes/build.py`). Everything else is code.
struct ForgeChroniclerDesk: View {
    let name: String
    let availability: OnboardingViewModel.NameAvailability
    /// Keyboard up: a smaller scribe and ledger.
    var compact = false

    enum Mood: Equatable {
        case waiting, reading, approves, refuses
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date()
    @State private var isVisible = false
    /// 0 → 1: the name being written in.
    @State private var ink: CGFloat = 0
    /// 0 → 1: the red line through a refused name.
    @State private var struck: CGFloat = 0
    @State private var sealed = false
    @State private var hop = 0
    @State private var shake = 0
    /// Bumped on every verdict, so a stale delayed step can tell it is stale.
    @State private var reaction = 0

    /// Earlier entries in the ledger, run past while he reads.
    private static let ledgerNames = ["Grimjaw", "Ashveil", "Bloodfang", "Ironhide", "Morgra",
                                      "Kael", "Thorne", "Ravenna", "Vex", "Degon"]
    private static let rowHeight: CGFloat = 28
    private static let poses = ["npc-chronicler", "npc-chronicler-check", "npc-chronicler-yes", "npc-chronicler-no"]

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    private var mood: Mood {
        guard trimmed.count >= 3 else { return .waiting }
        switch availability {
        case .idle, .checking: return .reading
        case .available: return .approves
        case .taken, .invalid: return .refuses
        }
    }

    private var poseAsset: String {
        switch mood {
        case .waiting: "npc-chronicler"
        case .reading: "npc-chronicler-check"
        case .approves: "npc-chronicler-yes"
        case .refuses: "npc-chronicler-no"
        }
    }

    /// Changes whenever there is something new to react to.
    private var verdictKey: String { "\(mood)-\(trimmed.lowercased())" }

    var body: some View {
        let height: CGFloat = compact ? 124 : 158
        // The painted scroll (`forge-scroll`, 72 pt) — its paper band is the middle two thirds.
        let ledgerHeight: CGFloat = compact ? 58 : 68
        let scribeHeight = height - ledgerHeight * 0.4 - 4
        let scribeWidth = scribeHeight * 0.98

        ZStack(alignment: .bottomLeading) {
            scribe
                .frame(width: scribeWidth, height: scribeHeight, alignment: .bottom)
                .offset(x: -LayoutConstants.spaceXS, y: -ledgerHeight * 0.4)

            bubble
                .padding(.leading, scribeWidth * 0.86)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            ledger
                .frame(height: ledgerHeight)
        }
        .frame(height: height)
        .animation(MotionConstants.snappy, value: verdictKey)
        .onAppear {
            isVisible = true
            react()
        }
        .onDisappear { isVisible = false }
        .onChange(of: verdictKey) { _, _ in react() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The Chronicler: ") + message)
    }

    // MARK: - The Chronicler

    private var scribe: some View {
        let paused = reduceMotion || !isVisible || scenePhase != .active
        let begun = start
        return TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            // Idle breathing: two points up and down.
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSince(begun)
            // All four poses stay loaded; the current one is shown (a cross-fade, no reload).
            ZStack(alignment: .bottom) {
                ForEach(Self.poses, id: \.self) { asset in
                    Image(asset)
                        .resizable()
                        .scaledToFit()
                        .opacity(asset == poseAsset ? 1 : 0)
                }
            }
            .offset(y: CGFloat(sin(t * 2) * 1.5))
        }
        .animation(.easeInOut(duration: 0.22), value: poseAsset)
        .phaseAnimator([0.0, -9.0, 0.0], trigger: hop) { content, y in
            content.offset(y: y)
        } animation: { _ in .easeOut(duration: 0.16) }
        .phaseAnimator([0.0, -3.5, 3.5, -2.0, 0.0], trigger: shake) { content, angle in
            content.rotationEffect(.degrees(angle), anchor: .bottom)
        } animation: { _ in .easeInOut(duration: 0.09) }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 4)
    }

    // MARK: - Speech

    private var message: Text {
        let n = trimmed
        switch mood {
        case .waiting:
            return n.isEmpty
                ? Text(tr("Name your hero, and I shall look it up in my ledger.", "Назови героя, и я поищу имя в своей книге."))
                : Text(tr("Keep going — three letters at least.", "Ещё немного: хотя бы три буквы."))
        case .reading:
            return GameTongue.shared.language == .en
                ? Text("“\(Text(n).italic())”… let me look…")
                : Text("«\(Text(n).italic())»… сейчас посмотрю…")
        case .approves:
            return GameTongue.shared.language == .en
                ? Text("Not a soul in my book by that name. \(Text(n).italic()) is yours.")
                : Text("В моей книге такого нет. \(Text(n).italic()): имя твоё.")
        case .refuses:
            return availability == .invalid
                ? Text(tr("Letters and digits only. My ledger takes no runes.", "Только буквы и цифры. Руны моя книга не берёт."))
                : (GameTongue.shared.language == .en
                    ? Text("Taken! Another hero signed \(Text(n).italic()) long ago.")
                    : Text("Занято! Другой герой давно расписался как \(Text(n).italic())."))
        }
    }

    private var bubble: some View {
        message
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, LayoutConstants.spaceMS + ChroniclerBubbleShape.tail)
            .padding(.trailing, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceSM)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ChroniclerBubbleShape().fill(DarkFantasyTheme.parchmentPaper))
            .shadow(color: DarkFantasyTheme.parchmentInk.opacity(0.25), radius: 1, y: 1)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 8, y: 4)
            .id(verdictKey)
            .transition(.opacity)
    }

    // MARK: - Ledger

    private var ledger: some View {
        // An old scroll between two oak rollers (2026-12-19, Art: "не тетрадка
        // разлинованная, а свиток, старая бумага"). The rollers never stretch;
        // the names are written on the paper band between them.
        GeometryReader { geo in
            let paperTop = geo.size.height * 0.17
            let paperBottom = geo.size.height * 0.18
            ZStack(alignment: .leading) {
                Image(decorative: "forge-scroll")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18),
                               resizingMode: .stretch)

                entry
                    .padding(.leading, 34)
                    .padding(.trailing, 64)
                    .padding(.top, paperTop)
                    .padding(.bottom, paperBottom)
                    .frame(maxHeight: .infinity)
                    .clipped()

                seal
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 26)
            }
        }
        .shadow(color: DarkFantasyTheme.forgeFireLight.opacity(0.12), radius: 10)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 8, y: 4)
    }

    @ViewBuilder
    private var entry: some View {
        switch mood {
        case .waiting:
            ledgerLine(Self.ledgerNames[0])
                .opacity(0.55)
        case .reading:
            rollingNames
        case .approves:
            ledgerLine(trimmed)
                .mask(alignment: .leading) {
                    GeometryReader { geo in
                        Rectangle().frame(width: geo.size.width * max(0, min(1, ink)))
                    }
                }
        case .refuses:
            ledgerLine(trimmed)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Path { p in
                            p.move(to: CGPoint(x: -4, y: geo.size.height * 0.55))
                            p.addLine(to: CGPoint(x: geo.size.width + 4, y: geo.size.height * 0.48))
                        }
                        .trim(from: 0, to: struck)
                        .stroke(DarkFantasyTheme.forgeLedgerRule, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    }
                }
                .fixedSize()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func ledgerLine(_ text: String) -> some View {
        Text(verbatim: text)
            .font(DarkFantasyTheme.ledgerScript)
            .foregroundStyle(DarkFantasyTheme.parchmentInk)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    /// The pages turning: earlier names run up past the reading line.
    private var rollingNames: some View {
        let paused = reduceMotion || !isVisible || scenePhase != .active
        let begun = start
        let names = Self.ledgerNames
        let row = Self.rowHeight
        // The names hang in an overlay of a clear box: an overlay never sizes its
        // host, so the column (20 rows) can't stretch the page — it did, and the
        // ledger covered the whole screen (2026-12-19).
        return Color.clear.overlay(alignment: .top) {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
                let t = timeline.date.timeIntervalSince(begun)
                let loop = row * CGFloat(names.count)
                let shift = CGFloat((t * 170).truncatingRemainder(dividingBy: Double(loop)))
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(0..<(names.count * 2), id: \.self) { i in
                        Text(verbatim: names[i % names.count])
                            .font(DarkFantasyTheme.ledgerScript)
                            .foregroundStyle(DarkFantasyTheme.parchmentInk.opacity(0.75))
                            .frame(height: row, alignment: .center)
                    }
                }
                .offset(y: -shift)
            }
        }
        .clipped()
    }

    private var seal: some View {
        // The painted red wax (the Descent map's seal).
        Image(decorative: "rush2-map-seal")
            .resizable()
            .scaledToFit()
            .frame(width: 40, height: 40)
        .rotationEffect(.degrees(sealed ? -12 : -32))
        .offset(y: sealed ? 0 : -22)
        .opacity(sealed ? 1 : 0)
        .shadow(color: DarkFantasyTheme.forgeWaxSealDark.opacity(0.6), radius: 2, y: 2)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 4, y: 3)
    }

    // MARK: - Reactions

    private func react() {
        reaction += 1
        let token = reaction
        ink = 0
        struck = 0
        sealed = false
        switch mood {
        case .approves:
            guard !reduceMotion else { ink = 1; sealed = true; return }
            hop += 1
            SFXManager.shared.play(.quillScratch)
            withAnimation(.easeOut(duration: 0.9)) { ink = 1 }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(850))
                guard token == reaction else { return }
                withAnimation(MotionConstants.springBouncy) { sealed = true }
                // Not `sealStamp`: that is the achievements' brass fanfare.
                SFXManager.shared.play(.waxStamp)
            }
        case .refuses:
            guard !reduceMotion else { struck = 1; return }
            shake += 1
            withAnimation(.easeOut(duration: 0.35)) { struck = 1 }
            SFXManager.shared.play(.uiError)
        case .waiting, .reading:
            break
        }
    }
}

/// The speech bubble, with its tail pointing left at the Chronicler.
struct ChroniclerBubbleShape: Shape {
    static let tail: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        let tail = Self.tail
        let body = CGRect(x: rect.minX + tail, y: rect.minY, width: max(0, rect.width - tail), height: rect.height)
        var path = Path(roundedRect: body, cornerRadius: LayoutConstants.radiusLG)
        let tailY = min(rect.minY + 26, rect.maxY - 12)
        path.move(to: CGPoint(x: body.minX, y: tailY - 8))
        path.addLine(to: CGPoint(x: rect.minX, y: tailY))
        path.addLine(to: CGPoint(x: body.minX, y: tailY + 8))
        path.closeSubpath()
        return path
    }
}
