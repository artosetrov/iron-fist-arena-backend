import SwiftUI

/// Settings as an alchemical machine (2026-12-26, Art's canvas, version 4). On
/// top a clock with the hero in the middle and four orbs: Profile, Game, Sound,
/// Graphics. Under it an iron plate with the chosen section. The way it is
/// drawn: `SettingsMachine`, `SettingsPieces`; what it says: `SettingsPages`.
struct SettingsDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(PushNotificationService.self) private var push
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var vm = SettingsViewModel()
    @State private var page: SettingsPage
    @State private var question: SettingsQuestion.Kind?
    #if DEBUG
    /// The Developer page: every strike of a storm shows him (`Omen`), until the app is closed.
    @State private var showsOmenAlways = Omen.test != nil
    /// The same page: the next launch fights by itself and weighs the fights (`BattleBenchView`).
    @State private var benchIsAsked = BattleBenchView.wish > 0
    #endif

    /// Where the iron plate begins on the 402-point board.
    private static let plateTop: CGFloat = 309

    init(opening page: SettingsPage = .tab(.profile)) {
        _page = State(initialValue: page)
    }

    private var hero: Character? { appState.currentCharacter ?? appState.userCharacters.first }

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / SettingsMachine.boardWidth
            ZStack(alignment: .topLeading) {
                machine(scale)
                plate(width: geo.size.width, height: max(geo.size.height - Self.plateTop * scale, 1))
                    .offset(y: Self.plateTop * scale)
                namePlate
                    .scaleEffect(scale)
                    .position(x: geo.size.width / 2, y: 316 * scale)
                header
                    .padding(.top, 46 * scale)
            }
        }
        .background(DarkFantasyTheme.loreNight)
        .ignoresSafeArea(.container)
        .overlay {
            if let question {
                SettingsQuestion(kind: question, isGuest: appState.isGuest, onStay: { self.question = nil }) {
                    self.question = nil
                    switch question {
                    case .logout: appState.logout()
                    case .delete: Task { await vm.deleteAccount(appState) }
                    }
                }
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .animation(.easeOut(duration: MotionConstants.fast), value: question)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: scenePhase) {
            // The player may come back from iPhone Settings with another answer.
            guard scenePhase == .active else { return }
            await push.checkPermissionStatus()
        }
    }

    // MARK: - The machine

    private func machine(_ scale: CGFloat) -> some View {
        SettingsMachine(
            tab: Binding(get: { page.root }, set: { page = .tab($0) }),
            hero: hero,
            isInner: page.isInner,
            marksProfile: appState.isGuest,
            language: language
        )
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: SettingsMachine.boardWidth * scale, height: SettingsMachine.boardHeight * scale,
               alignment: .topLeading)
    }

    private var header: some View {
        ZStack {
            Text(language("Settings", "Настройки"))
                .font(language == .en ? DarkFantasyTheme.gateTitle : language.titleFont)
                .foregroundStyle(DarkFantasyTheme.machineGilt)
                .shadow(color: DarkFantasyTheme.loreNight, radius: 0, y: 2)
                .shadow(color: DarkFantasyTheme.loreNight, radius: 8)
                .accessibilityAddTraits(.isHeader)
            HubLogoButton(action: page.isInner ? { page = page.parent } : nil)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, LayoutConstants.spaceSM)
        }
        .frame(height: LayoutConstants.touchMin)
    }

    private var namePlate: some View {
        Text(hero?.characterName ?? tr("Skargath", "Скаргат"))
            .font(DarkFantasyTheme.section)
            .foregroundStyle(DarkFantasyTheme.machineInk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .frame(width: 160, height: 38)
            .background { Image(decorative: "settings-brass-name").resizable() }
            .allowsHitTesting(false)
    }

    // MARK: - The iron plate

    private func plate(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .top) {
            // The rails and the cobwebs keep their size; the iron between them stretches.
            Image(decorative: "settings-panel")
                .resizable(capInsets: EdgeInsets(top: 120, leading: 60, bottom: 60, trailing: 60))
                .frame(width: width, height: height)
                .accessibilityHidden(true)
            EllipticalGradient(colors: [page.root.light.opacity(0.22), .clear], center: .top)
                .frame(height: 200)
                .padding(.horizontal, 18)
                .padding(.top, 23)
                .allowsHitTesting(false)
                .animation(.easeOut(duration: MotionConstants.normal), value: page.root)
            ScrollView {
                VStack(spacing: LayoutConstants.spaceSM) {
                    if page.isInner {
                        SettingsInnerHeading(title: page.title(language)) { page = page.parent }
                    }
                    content
                }
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.top, LayoutConstants.spaceMD)
                .padding(.bottom, LayoutConstants.spaceLG)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .id(page)
            .mask(fade)
            .padding(.horizontal, 18)
            .padding(.top, 25)
            .padding(.bottom, 25)
        }
        .frame(width: width, height: height)
    }

    /// Rows sink into the iron at both ends instead of being cut off.
    private var fade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, DarkFantasyTheme.loreNight], startPoint: .top, endPoint: .bottom)
                .frame(height: LayoutConstants.spaceMS)
            DarkFantasyTheme.loreNight
            LinearGradient(colors: [DarkFantasyTheme.loreNight, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: LayoutConstants.spaceLG)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .tab(.profile):
            SettingsProfilePage(vm: vm, open: { page = $0 }, onLogout: { question = .logout }, onDelete: { question = .delete })
        case .tab(.game):
            SettingsGamePage(vm: vm, open: { page = $0 })
        case .tab(.sound):
            SettingsSoundPage(vm: vm)
        case .tab(.graphics):
            SettingsGraphicsPage(vm: vm)
        case .language:
            SettingsLanguagePage()
        case .friends:
            ReferralSectionView()
        case .help:
            SettingsHelpPage(open: { page = $0 })
        case .support:
            SupportLetterForm { page = page.parent }
        case .developer:
            SettingsLinkRow(icon: "icon-design-system", title: language("Screen catalog", "Каталог экранов"),
                            note: language("All screens, Living dungeons switch", "Все экраны и Living dungeons")) {
                appState.mainPath.append(AppRoute.screenCatalog)
            }
            #if DEBUG
            SettingsLeverRow(icon: "icon-bolt", title: language("He looks at every strike", "Он смотрит в каждую молнию"),
                             note: language("The storm's omen, to check it", "Знамение грозы, для проверки"),
                             isOn: Binding(get: { showsOmenAlways }, set: {
                                 showsOmenAlways = $0
                                 Omen.test = $0 ? .every : nil
                             }))
            SettingsLeverRow(icon: "icon-fights", title: language("Battle bench at the next launch", "Замер боя при запуске"),
                             note: language("Close the game and open it again: ten fights by themselves, then the numbers",
                                            "Закрой игру и открой снова: десять боёв сами, потом цифры"),
                             isOn: Binding(get: { benchIsAsked }, set: {
                                 benchIsAsked = $0
                                 BattleBenchView.wish = $0 ? 10 : 0
                             }))
            #endif
        }
    }
}
