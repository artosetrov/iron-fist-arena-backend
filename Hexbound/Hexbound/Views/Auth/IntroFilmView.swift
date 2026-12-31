import AVFoundation
import Combine
import SwiftUI

/// The opening film, "The Throw" (2026-12-23): how five peoples cut a dead
/// god's bones into dice. It plays once, before the first hero is forged, and
/// replaced the three-page comic that ran after the forge.
///
/// `intro-film.mp4` holds the picture, the narrator, the music and the effects
/// in one file, so nothing here has to stay in sync with it. How it was made:
/// `docs/08_prompts/INTRO_FILM.md`.
enum IntroFilm {
    private static let seenKey = "introFilmSeen"

    static var isSeen: Bool { UserDefaults.standard.bool(forKey: seenKey) }
    static func markSeen() { UserDefaults.standard.set(true, forKey: seenKey) }
    /// The next account on this phone sees it again (`AppState.logout`).
    static func forget() { UserDefaults.standard.removeObject(forKey: seenKey) }

    /// The narrator's lines for a player who can't hear him.
    struct Line {
        let from: Double
        let to: Double
        let text: String
    }

    static let lines: [Line] = [
        Line(from: 0.55, to: 3.20, text: tr("You want to know how the world ended?", "Хочешь знать, как кончился мир?")),
        Line(from: 3.35, to: 4.90, text: tr("We rolled for it.", "Мы разыграли его в кости.")),
        Line(from: 5.35, to: 7.10, text: tr("A god died here.", "Здесь умер бог.")),
        Line(from: 7.30, to: 8.35, text: tr("Nobody wept.", "Никто не плакал.")),
        Line(from: 8.45, to: 9.60, text: tr("We brought saws.", "Мы принесли пилы.")),
        Line(from: 9.90, to: 11.75, text: tr("We carved his bones into dice,", "Из его костей мы вырезали кости,")),
        Line(from: 11.80, to: 14.10, text: tr("and hammered runes into them.", "и вбили в них руны.")),
        Line(from: 14.35, to: 17.50, text: tr("Then he breathed out, one last time.", "А потом он выдохнул. В последний раз.")),
        Line(from: 17.65, to: 19.10, text: tr("We named it the Hex.", "Мы назвали это Hex.")),
        Line(from: 19.25, to: 20.80, text: tr("Men prayed.", "Люди молились.")),
        Line(from: 20.90, to: 22.30, text: tr("Orcs laughed.", "Орки смеялись.")),
        Line(from: 22.35, to: 23.90, text: tr("The dead got up.", "Мёртвые встали.")),
        Line(from: 23.95, to: 25.95, text: tr("Demons came to feed.", "Демоны пришли жрать.")),
        Line(from: 26.00, to: 28.00, text: tr("And the beasts learned to hunt.", "А звери научились охотиться.")),
        Line(from: 28.10, to: 31.40, text: tr("Now every quarrel has one law.", "Теперь у любой ссоры один закон.")),
        Line(from: 32.00, to: 33.25, text: tr("Throw the bones.", "Бросай кости.")),
        Line(from: 33.50, to: 37.50, text: tr("Below the city, a hundred horrors wait their turn.", "Под городом сотня тварей ждёт своей очереди.")),
        Line(from: 37.70, to: 39.70, text: tr("And above them all...", "А над ними всеми...")),
        Line(from: 39.85, to: 40.80, text: "him."),
        Line(from: 40.90, to: 43.90, text: tr("He has never lost a throw.", "Он не проиграл ни одного броска.")),
        Line(from: 44.90, to: 46.90, text: tr("I should know.", "Уж я-то знаю.")),
        Line(from: 47.05, to: 49.00, text: tr("I bet everything I had.", "Я поставил всё, что имел.")),
        Line(from: 49.25, to: 51.20, text: tr("Your throw.", "Твой бросок.")),
    ]
}

struct IntroFilmView: View {
    /// Called once: the film ended, was skipped or could not play.
    let onFinish: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var player = AVPlayer()
    @State private var finished = false
    private let settings = SettingsManager.shared

    /// On a tall phone a 9 : 16 film leaves bars. It may grow this much past
    /// the screen's width to shrink them; more would cut the crest at the end.
    private static let overscan: CGFloat = 1.08
    /// Seconds without a first frame before the player is let through.
    private static let patience: Double = 6

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss

            GeometryReader { geo in
                let film = Self.filmSize(in: geo.size)
                FilmLayer(player: player)
                    .frame(width: film.width, height: film.height)
                    .mask { edges(bars: film.height < geo.size.height - 1) }
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        // Unplugged headphones pause the player with nothing else to tell us.
        .onTapGesture { if !finished { player.play() } }
        .overlay(alignment: .topTrailing) { controls }
        .overlay(alignment: .bottom) { captions }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear(perform: start)
        .onDisappear {
            player.pause()
            AudioManager.shared.restoreBGM(for: .film)
        }
        .onChange(of: scenePhase) { _, phase in
            guard !finished else { return }
            if phase == .active { player.play() } else { player.pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime).receive(on: DispatchQueue.main)) { note in
            guard let item = note.object as? AVPlayerItem, item === player.currentItem else { return }
            finish("watched")
        }
        .task { await watchForFailure() }
    }

    // MARK: - Picture

    /// The whole height on a 9 : 16 phone or a wider screen; on a tall one a
    /// little wider than the screen.
    static func filmSize(in screen: CGSize) -> CGSize {
        let height = min(screen.height, screen.width * overscan * 16 / 9)
        return CGSize(width: height * 9 / 16, height: height)
    }

    /// Where there are bars, the film sinks into them instead of ending on a line.
    private func edges(bars: Bool) -> LinearGradient {
        LinearGradient(
            stops: bars
                ? [.init(color: .clear, location: 0), .init(color: .black, location: 0.06),
                   .init(color: .black, location: 0.94), .init(color: .clear, location: 1)]
                : [.init(color: .black, location: 0), .init(color: .black, location: 1)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Controls

    private var controls: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Button(action: toggleSound) {
                Image(settings.isMuted ? "hud-sound-off" : "hud-sound-on")
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
            }
            .buttonStyle(.forgedIcon(.round, size: 40))
            .accessibilityLabel(settings.isMuted ? "Turn sound on" : "Turn sound off")

            Button(tr("Skip", "Пропустить")) { finish("skipped") }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textPrimary))
                .accessibilityLabel("Skip the intro")
        }
        .padding(.trailing, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
    }

    /// The game's own sound switch, the one in Settings: a player who silenced
    /// the film would not want the menu's music to start after it.
    private func toggleSound() {
        settings.isMuted.toggle()
        player.volume = volume
        AudioManager.shared.syncVolume()
        AmbientManager.shared.syncVolume()
    }

    // MARK: - Captions

    /// Shown when the sound is off, or when the phone asks for captions.
    private var needsCaptions: Bool {
        volume <= 0 || UIAccessibility.isClosedCaptioningEnabled
            || AVAudioSession.sharedInstance().outputVolume <= 0
    }

    private var captions: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            let now = player.currentTime().seconds
            if needsCaptions, let line = IntroFilm.lines.first(where: { now >= $0.from && now < $0.to }) {
                Text(line.text)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.bottom, LayoutConstants.space2XL)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Playback

    /// The game's sliders start at 0.2 and the film is one finished mix: at
    /// that level the narrator is a whisper. It follows the sliders, louder.
    private var volume: Float {
        settings.isMuted ? 0 : min(1, max(settings.bgmVolume, settings.sfxVolume) * 3)
    }

    private func start() {
        guard player.currentItem == nil else { return }
        // The menu's track keeps its place, unheard: stopping it would close
        // the audio session under the film.
        AudioManager.shared.duckBGM(for: .film)
        guard let url = Bundle.main.url(forResource: "intro-film", withExtension: "mp4") else {
            finish("failed")
            return
        }
        player.allowsExternalPlayback = false
        player.actionAtItemEnd = .pause
        player.volume = volume
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        AnalyticsService.shared.track(.onboardingStep, ["step": "intro_film", "action": "shown"])
    }

    /// A film that can't play must never hold a new player at the door.
    private func watchForFailure() async {
        var waited = 0.0
        while !finished {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            if player.currentItem?.status == .failed { return finish("failed") }
            guard scenePhase == .active, player.currentTime().seconds <= 0 else { continue }
            waited += 0.5
            if waited >= Self.patience { return finish("failed") }
        }
    }

    private func finish(_ how: String) {
        guard !finished else { return }
        finished = true
        let seconds = player.currentTime().seconds
        AnalyticsService.shared.track(.onboardingStep, [
            "step": "intro_film",
            "action": .string(how),
            "seconds": .int(seconds.isFinite ? Int(seconds) : 0),
        ])
        player.pause()
        AudioManager.shared.restoreBGM(for: .film)
        IntroFilm.markSeen()
        onFinish()
    }
}

/// The bare picture: `VideoPlayer` brings its own controls and gestures.
private struct FilmLayer: UIViewRepresentable {
    let player: AVPlayer

    final class LayerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
    }

    func makeUIView(context: Context) -> LayerView {
        let view = LayerView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        if let layer = view.layer as? AVPlayerLayer {
            layer.player = player
            layer.videoGravity = .resizeAspect
        }
        return view
    }

    func updateUIView(_ view: LayerView, context: Context) {}

    static func dismantleUIView(_ view: LayerView, coordinator: ()) {
        (view.layer as? AVPlayerLayer)?.player = nil
    }
}
