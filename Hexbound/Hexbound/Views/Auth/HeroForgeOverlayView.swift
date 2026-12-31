import SwiftUI

// MARK: - Hero Forge Overlay (BUG-08)
//
// Root-level cover shown while the destination screen (`.game` /
// `.characterSelect`) mounts its first frame after "Enter the city". Owned by
// `HexboundApp` via `appState.isForgingHero`; it persists across the
// `currentScreen` cross-fade, covering the moment when the new root view is
// synchronously decoding its backdrops.
//
// Since the Forge Stage redesign (2026-10-16) the forging itself happens in
// `ForgeCeremonyView`, so this cover only says the gates are opening.
struct HeroForgeOverlayView: View {
    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.92)
                .ignoresSafeArea()

            VStack(spacing: LayoutConstants.spaceMD) {
                HexPulseLoader(.standard)

                Text(tr("The gates open...", "Ворота открываются..."))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Entering the city")
    }
}

// MARK: - Forge Ceremony (the Deck of Fate → the hero)

/// Full-screen ceremony after FORGE HERO: the Fate Dragon deals the cards while
/// the server creates the hero (`FateDeckScene`), then the hero's card rests in
/// the player's hand with his real starting stats and Grotmund's greeting.
/// A tap skips to the card. Reduce Motion goes straight to it.
struct ForgeCeremonyView: View {
    @Bindable var vm: OnboardingViewModel
    let onEnterCity: () -> Void

    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// The story's zero. Moves when the story waits for the server or is skipped.
    @State private var start = Date.now
    @State private var born = Date.now
    @State private var slot: CGRect = .zero
    @State private var finaleShown = false
    @State private var scoreStarted = false
    @State private var film: FateDragonFilm?
    /// The choir has sounded: it must not start over when the clock moves.
    @State private var heroBorn = false
    /// The server has answered and the clock knows it.
    @State private var arrived = false
    @State private var tilt: CGSize = .zero

    private var hero: Character? { vm.createdCharacter }

    private var accent: Color {
        DarkFantasyTheme.classColor(for: hero?.characterClass ?? vm.selectedClass ?? .warrior)
    }

    private var card: FateCard? {
        hero.map {
            FateCard(tier: HeroCardTier(level: $0.level), characterClass: $0.characterClass, name: $0.characterName,
                     level: $0.level, skinKey: $0.avatar ?? vm.selectedSkinKey, seed: $0.id)
        }
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.78).ignoresSafeArea()

            GeometryReader { geo in
                TimelineView(.animation(paused: reduceMotion && finaleShown)) { timeline in
                    FateDeckScene(
                        t: storyTime(at: timeline.date),
                        idle: reduceMotion ? 0 : timeline.date.timeIntervalSince(born),
                        size: geo.size,
                        hero: card,
                        origin: hero?.origin ?? vm.selectedOrigin ?? .human,
                        heroClass: hero?.characterClass ?? vm.selectedClass ?? .warrior,
                        accent: accent,
                        slot: slot,
                        tilt: tilt,
                        film: film
                    )
                }
            }
            .ignoresSafeArea()

            finale
        }
        .contentShape(Rectangle())
        .onTapGesture { skip() }
        .onAppear {
            // The card resolves his look through the cache; the app itself fills
            // it only on ENTER.
            if film == nil, !reduceMotion { film = FateDragonFilm() }
            if !vm.allSkins.isEmpty { cache.cacheSkins(vm.allSkins) }
        }
        .onChange(of: hero != nil) { _, ready in
            if ready { heroArrived() }
        }
        .onChange(of: scenePhase) { _, phase in
            // The system stops the film when the app leaves the screen; the
            // story's clock runs on.
            if phase == .active { syncFilm() }
        }
        .task(id: start) { await tellStory() }
        .onDisappear {
            film?.stop()
            AudioManager.shared.stopSting()
            AudioManager.shared.restoreBGM(for: .ceremony)
        }
    }

    // MARK: Clock

    private func storyTime(at now: Date) -> Double {
        let t = max(0, now.timeIntervalSince(start))
        if hero == nil { return reduceMotion ? 0 : min(t, FateDeck.hold) }
        return reduceMotion ? FateDeck.end : min(t, FateDeck.end)
    }

    /// The story stood at `hold` while the server worked: it goes on from there.
    /// Whoever notices him first calls this, the view's update or the story's
    /// own wait; the second call does nothing.
    private func heroArrived() {
        guard hero != nil, !arrived else { return }
        arrived = true
        if reduceMotion {
            start = Date.now.addingTimeInterval(-FateDeck.end)
        } else if Date.now.timeIntervalSince(start) > FateDeck.hold {
            start = Date.now.addingTimeInterval(-FateDeck.hold)
        } else if storyTime(at: .now) > FateDragonFilm.rests {
            // The dragon was idling; the story itself never stopped.
            syncFilm()
        }
    }

    /// Puts the film where the story is.
    private func syncFilm() {
        guard !reduceMotion, let film else { return }
        let now = storyTime(at: .now)
        if hero == nil, now >= FateDragonFilm.rests {
            film.idle()
        } else if now >= FateDragonFilm.opens, now < FateDragonFilm.closes {
            film.play(from: now)
        }
    }

    private func skip() {
        guard hero != nil, !reduceMotion, storyTime(at: .now) < FateDeck.skipTo else { return }
        SFXManager.shared.play(.torchIgnite)
        start = Date.now.addingTimeInterval(-FateDeck.skipTo)
    }

    /// The ceremony's own score, one piece cut in two where the server may hold
    /// the story: `rise` ends in a drone that can wait, `triumph` picks up on
    /// the next bar and lands its choir on the hero's birth.
    private enum Score {
        static let rise = "music-fate-rise.m4a"
        static let triumph = "music-fate-triumph.m4a"
        static let triumphAt: Double = 7.13
        static let bornAt: Double = 9.5
        static let endsAt: Double = 20
    }

    /// Sounds and the finale, on the story's clock. Restarts when the clock moves.
    private func tellStory() async {
        let clock = start
        let beats: [(at: Double, play: @MainActor () -> Void)] = [
            (0.25, { SFXManager.shared.play(.thunderRumble) }),
            (0.35, { SFXManager.shared.play(.dragonWings) }),
            // Until now the film waits on its first frame for him to come near.
            (FateDragonFilm.opens, { film?.play(from: FateDragonFilm.opens) }),
            (1.1, { SFXManager.shared.play(.dragonRoar) }),
            (2.27, { SFXManager.shared.play(.thunderRumble) }),
            (2.28, { SFXManager.shared.play(.rockCrumble); HapticManager.heavy() }),
            (2.65, { SFXManager.shared.play(.shellShuffle); HapticManager.medium() }),
            (FateDeck.originTurns, { SFXManager.shared.play(.scrollUnfurl) }),
            (FateDeck.classTurns, { SFXManager.shared.play(.scrollUnfurl) }),
            // No hero yet: he waits where he stands. Once there is one the clock
            // jumps to `hold` and the film with it, under a lightning strike.
            (FateDragonFilm.rests, { if hero == nil { film?.idle() } }),
            // Race and class fly into the middle card.
            (FateDeck.joinStarts, { SFXManager.shared.play(.torchIgnite) }),
            (FateDeck.joined, { SFXManager.shared.play(.anvilStrike); HapticManager.heavy() }),
            (7.03, { SFXManager.shared.play(.thunderRumble) }),
            (Score.triumphAt, { AudioManager.shared.playSting(Score.triumph) }),
            (7.15, { SFXManager.shared.play(.dragonBreath); HapticManager.heavy() }),
            (Score.bornAt, { heroBorn = true; HapticManager.success() }),
            (10.45, { SFXManager.shared.play(.thunderRumble) }),
            (10.6, { SFXManager.shared.play(.dragonWings); HapticManager.medium() }),
            (12.3, { finaleShown = true }),
            (FateDragonFilm.closes, { film?.stop() }),
            (Score.endsAt, { AudioManager.shared.restoreBGM(for: .ceremony) }),
        ]
        let from = reduceMotion ? (hero == nil ? 0 : 12.2) : Date.now.timeIntervalSince(start)
        if !scoreStarted, !reduceMotion, from < Score.triumphAt {
            scoreStarted = true
            AudioManager.shared.duckBGM(for: .ceremony)
            AudioManager.shared.playSting(Score.rise, from: from)
        }
        // Skipped ahead (or reduced motion): straight to the choir.
        if hero != nil, from > Score.bornAt, !heroBorn {
            heroBorn = true
            AudioManager.shared.duckBGM(for: .ceremony)
            AudioManager.shared.playSting(Score.triumph, from: Score.bornAt - Score.triumphAt)
        }
        if from >= FateDragonFilm.opens { syncFilm() }
        for beat in beats where beat.at > from + 0.001 {
            if reduceMotion, beat.at < 12 { continue }
            // Past `hold` nothing happens until there is a hero.
            if beat.at > FateDeck.hold, hero == nil {
                while hero == nil {
                    try? await Task.sleep(for: .milliseconds(50))
                    if Task.isCancelled { return }
                }
                heroArrived()
            }
            // A moved clock starts a new telling; this one must not play over it.
            guard start == clock else { return }
            let wait = beat.at - Date.now.timeIntervalSince(clock)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled, start == clock else { return }
            beat.play()
        }
    }

    // MARK: Finale

    private var finale: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            DescentInkedTitle(text: tr("A Hero Is Born", "Герой родился"), font: DarkFantasyTheme.gateTitle)
                .padding(.top, LayoutConstants.spaceSM)
                .modifier(FinaleReveal(shown: finaleShown, delay: 0, rise: -14))
                .accessibilityAddTraits(.isHeader)

            // The card flies here (`FateDeckScene.slot`); a finger tilts it.
            GeometryReader { geo in
                let width = min(FateDeck.cardWidth, geo.size.width * 0.7, geo.size.height / FateCardView.aspect)
                Color.clear
                    .frame(width: max(1, width), height: max(1, width * FateCardView.aspect))
                    .contentShape(Rectangle())
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { slot = $0 }
                    .gesture(tiltGesture(width: max(1, width)))
                    .allowsHitTesting(finaleShown)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .accessibilityElement()
                    .accessibilityLabel(cardLabel)
                    .accessibilityHidden(!finaleShown)
            }

            if let hero {
                ForgeFinalePanel(vm: vm, hero: hero, shown: finaleShown, onEnterCity: onEnterCity)
            } else {
                // Holds the panel's place, so the slot doesn't jump when he arrives.
                Color.clear.frame(height: 250)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
        .accessibilityElement(children: .contain)
    }

    private var cardLabel: String {
        guard let hero else { return tr("Forging \(vm.displayName)", "Куётся \(vm.displayName)") }
        return tr("\(hero.characterName), \(hero.origin.displayName) \(hero.characterClass.displayName), level \(hero.level)", "\(hero.characterName), \(hero.origin.displayName) \(hero.characterClass.displayName), уровень \(hero.level)")
    }

    private func tiltGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let x = (value.location.x / width - 0.5) * 2
                let y = (value.location.y / (width * FateCardView.aspect) - 0.5) * 2
                withAnimation(MotionConstants.snappy) {
                    tilt = CGSize(width: min(max(x, -1), 1), height: min(max(y, -1), 1))
                }
            }
            .onEnded { _ in withAnimation(MotionConstants.spring) { tilt = .zero } }
    }
}

/// Under the card: who he is, his three best stats on one forged plate,
/// Grotmund's word, the way in.
private struct ForgeFinalePanel: View {
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @Bindable var vm: OnboardingViewModel
    let hero: Character
    let shown: Bool
    let onEnterCity: () -> Void

    private var accent: Color { DarkFantasyTheme.classColor(for: hero.characterClass) }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(hero.origin.iconAsset)
                    .resizable().scaledToFit()
                    .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                    .accessibilityHidden(true)
                Text("\(hero.origin.displayName) \(hero.characterClass.displayName)")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(accent)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                Image(hero.characterClass.iconAsset)
                    .resizable().scaledToFit()
                    .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                    .accessibilityHidden(true)
            }
            .modifier(FinaleReveal(shown: shown, delay: 0.1, rise: 10))

            HStack(spacing: 0) {
                ForEach(Array(topStats.enumerated()), id: \.element.key) { index, stat in
                    VStack(spacing: 0) {
                        Text("\(stat.value)")
                            .font(DarkFantasyTheme.numeralLarge)
                            .foregroundStyle(index == 0 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
                            .monospacedDigit()
                        Text(ForgeStat.name(stat.key))
                            .font(DarkFantasyTheme.buttonLabelCompact)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedWell(tint: accent)
            .modifier(FinaleReveal(shown: shown, delay: 0.2, rise: 12))

            VStack(spacing: LayoutConstants.space2XS) {
                Text(language("“\(greeting)”", "«\(language.city(greeting))»"))
                    .font(DarkFantasyTheme.body)
                    .italic()
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(language.city("Grotmund"))
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(DarkFantasyTheme.gold)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
            .accessibilityElement(children: .combine)
            .modifier(FinaleReveal(shown: shown, delay: 0.35, rise: 12))

            Button(action: onEnterCity) {
                Text(tr("Enter Dregmar", "Войти в Дрегмар"))
            }
            .buttonStyle(.primary)
            .modifier(FinaleReveal(shown: shown, delay: 0.5, rise: 16))
        }
        .allowsHitTesting(shown)
        .accessibilityHidden(!shown)
        .onChange(of: shown, initial: true) { _, now in
            if now { NPCVoice.shared.speak(greeting, in: language) }
        }
        .onDisappear { NPCVoice.shared.stop(greeting) }
    }

    /// Main stat first, then the two highest of the rest — real server values.
    private var topStats: [(key: String, value: Int)] {
        let main = vm.options.classes[hero.characterClass.rawValue]?.mainStat ?? "str"
        let all = ForgeStat.order.compactMap { key -> (key: String, value: Int)? in
            guard let value = ForgeStat.value(key, of: hero) else { return nil }
            return (key, value)
        }
        let mainEntry = all.first { $0.key == main }
        let rest = all.filter { $0.key != main }.sorted { $0.value > $1.value }
        return Array(([mainEntry].compactMap { $0 } + rest).prefix(3))
    }

    private var greeting: String {
        switch hero.characterClass {
        case .warrior: "Another blade for the Arena. Make them remember the name."
        case .rogue: "Quiet feet. Good. The Arena loves a knife it never saw coming."
        case .mage: "Mind the curtains with that fire. The Arena will not."
        case .tank: "A wall with legs. The Arena breaks most things — not you, I wager."
        }
    }
}

/// Fades a piece of the finale in and settles it into place.
private struct FinaleReveal: ViewModifier {
    let shown: Bool
    let delay: Double
    let rise: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : rise)
            .animation(.easeOut(duration: 0.45).delay(delay), value: shown)
    }
}
