import SwiftUI

/// What is written on the iron plate under the machine: the four tabs and the
/// pages behind them.
enum SettingsPage: Hashable {
    case tab(SettingsTab)
    case language, friends, help, support, developer

    /// The orb that stays lit over it.
    var root: SettingsTab {
        switch self {
        case .tab(let tab): tab
        case .language: .game
        case .friends, .help, .support, .developer: .profile
        }
    }

    var isInner: Bool { self != .tab(root) }

    /// Where the way back leads.
    var parent: SettingsPage { self == .support ? .help : .tab(root) }

    func title(_ language: GameLanguage) -> String {
        switch self {
        case .tab(let tab): tab.title(language)
        case .language: language("Language", "Язык")
        case .friends: language("Invite friends", "Позвать друзей")
        case .help: language("Help and rules", "Помощь и правила")
        case .support: language("Write to support", "Написать в поддержку")
        case .developer: language("Developer", "Разработчик")
        }
    }
}

/// The heading of an inner page; it leads back.
struct SettingsInnerHeading: View {
    let title: String
    let onBack: () -> Void
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            onBack()
        } label: {
            HStack(spacing: LayoutConstants.spaceMS) {
                GameGlyph("chevron.left")
                    .font(DarkFantasyTheme.iconMedium.weight(.heavy))
                    .foregroundStyle(DarkFantasyTheme.machineGilt)
                SettingsHeading(title)
                Spacer(minLength: 0)
            }
            .frame(minHeight: LayoutConstants.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.settingsKey)
        .accessibilityLabel(title + ", " + language("back", "назад"))
    }
}

// MARK: - Profile

struct SettingsProfilePage: View {
    let vm: SettingsViewModel
    let open: (SettingsPage) -> Void
    let onLogout: () -> Void
    let onDelete: () -> Void

    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private static let mostHeroes = 5

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            progress
            heroes
            if appState.currentCharacter != nil {
                SettingsLinkRow(icon: "settings-icon-hands", title: SettingsPage.friends.title(language),
                                note: language("Gold and gems for each", "Золото и камни за каждого")) { open(.friends) }
            }
            SettingsLinkRow(icon: "settings-icon-lantern", title: SettingsPage.help.title(language),
                            note: language("Support, privacy, terms", "Поддержка и документы")) { open(.help) }
            #if DEBUG
            if appState.isAdmin, appState.currentScreen == .game {
                SettingsLinkRow(icon: "icon-dev-panel", title: SettingsPage.developer.title(language),
                                note: language("Admins only", "Только для админов")) { open(.developer) }
            }
            #endif
            SettingsLinkRow(icon: "settings-icon-door", title: language("Log out", "Выйти"),
                            note: appState.isGuest
                                ? language("Heroes stay on this iPhone", "Герои останутся на этом айфоне")
                                : language("Heroes stay on the server", "Герои останутся на сервере"),
                            action: onLogout)
            SettingsLinkRow(icon: "settings-icon-tomb", title: language("Delete account", "Удалить аккаунт"),
                            note: language("Heroes, gear and gold, forever", "Герои, вещи и золото, навсегда"),
                            ink: DarkFantasyTheme.machineDanger, action: onDelete)
                .disabled(vm.isDeleting)
            Text("Skargath v\(AppConstants.appVersion) (\(AppConstants.buildNumber))")
                .font(DarkFantasyTheme.loreLabel)
                .foregroundStyle(DarkFantasyTheme.machineNote)
                .padding(.top, LayoutConstants.spaceXS)
        }
    }

    /// The account's address; nil for one the server made up for a guest.
    private var boundEmail: String? {
        guard let email = appState.currentUser?.email, email.contains("@"),
              !email.lowercased().hasSuffix("@guest.ironfist.local") else { return nil }
        return email
    }

    @ViewBuilder
    private var progress: some View {
        if appState.isGuest {
            Text(language("Progress is not saved", "Прогресс не сохранён"))
                .font(language.machineNote)
                .foregroundStyle(DarkFantasyTheme.machineWarn)
            Text(language("Your heroes are tied to this iPhone. Lose it and they are gone.",
                          "Герои привязаны к этому айфону. Потеряешь его, и их не вернуть."))
                .font(language.machineText)
                .foregroundStyle(DarkFantasyTheme.machineIvory)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            SettingsPlateButton(title: language("Save progress", "Сохранить"), plate: .enamel) {
                vm.saveProgress(appState)
            }
        } else {
            // Bound, and to whom: nothing in the game named the address a hero went to,
            // so a typo in it could not be noticed (QA 2026-12-28).
            if let email = boundEmail {
                SettingsNote(language("Saved to \(email)", "Сохранено: \(email)"))
            } else {
                SettingsNote(language("Progress is saved", "Прогресс сохранён"))
            }
        }
    }

    @ViewBuilder
    private var heroes: some View {
        let count = appState.userCharacters.count
        let canSwitch = count > 1
        let canCreate = count < Self.mostHeroes
        if canSwitch || canCreate {
            HStack(spacing: LayoutConstants.spaceSM) {
                if canSwitch {
                    SettingsPlateButton(title: language("Switch", "Сменить"), plate: canCreate ? .brassHalf : .brassWide) {
                        HapticManager.medium()
                        vm.switchHero(appState)
                    }
                    .accessibilityLabel(language("Switch hero", "Сменить героя"))
                }
                if canCreate {
                    SettingsPlateButton(title: (canSwitch ? language("New", "Новый") : language("New Hero", "Новый герой")) + " \(count)/\(Self.mostHeroes)",
                                        plate: canSwitch ? .brassHalf : .brassWide) {
                        HapticManager.medium()
                        vm.newHero(appState)
                    }
                    .accessibilityLabel(language("New hero, \(count) of \(Self.mostHeroes) places taken",
                                                 "Новый герой, занято \(count) из \(Self.mostHeroes)"))
                }
            }
        }
    }
}

// MARK: - Game

struct SettingsGamePage: View {
    @Bindable var vm: SettingsViewModel
    let open: (SettingsPage) -> Void

    @Environment(AppState.self) private var appState
    @Environment(PushNotificationService.self) private var push
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    @Bindable private var settings = SettingsManager.shared

    private var isBlocked: Bool { push.permissionStatus == .denied }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            SettingsLinkRow(icon: "settings-icon-globe", title: SettingsPage.language.title(language),
                            note: language.name) { open(.language) }
            SettingsLeverRow(icon: "settings-icon-shake", title: language("Vibration", "Вибрация"),
                             note: language("Hits, buttons, dice", "Удары и кости"), isOn: $vm.vibrates)
            SettingsLeverRow(icon: "icon-map", title: language("Quest marks", "Метки заданий"),
                             note: language("On the maps and in the city", "На картах и в городе"), isOn: $settings.marksQuests)
            // At the gate there is no city to walk through yet.
            if appState.currentScreen == .game, appState.currentCharacter != nil {
                SettingsLinkRow(icon: "hud-quests", title: language("Replay tutorial", "Пройти обучение"),
                                note: language("City, a real fight, shop", "Город, настоящий бой, лавка")) {
                    vm.replayTutorial(appState)
                }
            }
            reminders
        }
    }

    @ViewBuilder
    private var reminders: some View {
        let title = language("Reminders", "Напоминания")
        if isBlocked {
            SettingsHeading(title)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .padding(.leading, LayoutConstants.spaceSM)
            Text(language("Notifications for Skargath are off in iPhone Settings.",
                          "Уведомления Skargath выключены в настройках айфона."))
                .font(language.machineText)
                .foregroundStyle(DarkFantasyTheme.machineIvory)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, LayoutConstants.spaceSM)
            SettingsPlateButton(title: language("Open iPhone Settings", "Открыть настройки")) {
                guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
        } else {
            SettingsLeverHeading(title: title, isOn: Binding(
                get: { vm.reminds },
                set: { isOn in Task { await push.setNotifications(on: isOn) } }
            ))
            if vm.reminds {
                SettingsLeverRow(icon: "icon-stamina", title: language("Stamina is full", "Силы восстановились"),
                                 isOn: $vm.remindsOfStamina)
                SettingsLeverRow(icon: "icon-gold-mine", title: language("Mine cart is full", "Вагонетка полна"),
                                 isOn: $vm.remindsOfMine)
            } else {
                SettingsNote(language("The game stays silent while you are away.", "Пока тебя нет, игра молчит."))
            }
        }
    }
}

struct SettingsLanguagePage: View {
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private let columns = [GridItem(.flexible(), spacing: LayoutConstants.spaceSM), GridItem(.flexible())]

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            LazyVGrid(columns: columns, spacing: LayoutConstants.spaceSM) {
                ForEach(GameLanguage.allCases) { option in
                    SettingsOptionKey(title: option.name, size: .half, font: option.machineText, sinks: false,
                                      isOn: option == language) { language = option }
                }
            }
            SettingsNote(language("Text and voices. In Russian so far: the Book, the talk of the city and these settings.",
                                  "На русском пока Книга, разговоры в городе и эти настройки. Остальное на английском."))
        }
    }
}

// MARK: - Sound

struct SettingsSoundPage: View {
    let vm: SettingsViewModel
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            SettingsLeverHeading(title: language("All sound", "Весь звук"), isOn: Binding(
                get: { vm.isAnythingHeard },
                set: { _ in vm.toggleAllSound() }
            ))
            volume(.effects, icon: "settings-icon-swords", title: language("Effects", "Эффекты"), liquid: DarkFantasyTheme.machineOil)
            volume(.music, icon: "settings-icon-lute", title: language("Music", "Музыка"), liquid: DarkFantasyTheme.machineMercury)
            volume(.voices, icon: "settings-icon-voice", title: language("Voices", "Голоса"), liquid: DarkFantasyTheme.machineBlood)
            SettingsNote(language("Tap a name to silence it.", "Нажми на имя, чтобы заглушить."))
        }
    }

    private func volume(_ channel: SettingsViewModel.Channel, icon: String, title: String, liquid: [Color]) -> some View {
        SettingsVolume(icon: icon, title: title, liquid: liquid, isHeard: vm.isHeard(channel), level: vm.level(channel),
                       onTap: { vm.toggle(channel) }, onTurn: { vm.setLevel($0, of: channel) })
    }
}

// MARK: - Graphics

struct SettingsGraphicsPage: View {
    @Bindable var vm: SettingsViewModel
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            SettingsGlassView(sharpness: vm.graphics.sharpness, weather: vm.graphics.weather)
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(SettingsViewModel.Preset.allCases) { preset in
                    SettingsOptionKey(title: name(preset), isOn: vm.preset == preset) { vm.choose(preset) }
                }
            }
            SettingsNote(note)
                .frame(minHeight: 40)
            SettingsRowFace(icon: "icon-stamina-timer", title: language("Smoothness", "Плавность"),
                            note: language("Frames a second", "Кадры в сек.")) {
                HStack(spacing: LayoutConstants.space2XS) {
                    ForEach([30, 60], id: \.self) { frames in
                        SettingsOptionKey(title: "\(frames)", size: .small, font: DarkFantasyTheme.numeral, sinks: false,
                                          isOn: vm.graphics.frames == frames) { vm.graphics.frames = frames }
                            .frame(width: 54)
                            .accessibilityLabel(language("\(frames) frames a second", "\(frames) кадров в секунду"))
                    }
                }
            }
            sharpness
            SettingsLeverRow(icon: "icon-flame", title: language("Weather, sparks", "Погода и искры"),
                             note: language("Rain, fog, embers", "Дождь, туман, угли"), isOn: $vm.graphics.weather)
            skyPlate
            SettingsLeverRow(icon: "icon-skull-laugh", title: language("Arena crowd", "Трибуны"),
                             note: language("Shouts and rotten food", "Орут и кидаются"), isOn: $vm.graphics.crowd)
            SettingsLeverRow(icon: "icon-losses", title: language("Screen shake", "Тряска экрана"),
                             note: language("On heavy hits", "От ударов"), isOn: $vm.graphics.shake)
            SettingsLeverRow(icon: "icon-frost", title: language("Ease off when hot", "Беречь при нагреве"),
                             note: language("Also in Low Power Mode", "И экономит заряд"), isOn: $vm.graphics.easesOff)
        }
    }

    private var sharpness: some View {
        let title = language("Sharpness", "Чёткость")
        let names = [language("Low", "Мин"), language("Mid", "Норм"), language("High", "Макс")]
        return HStack(spacing: LayoutConstants.spaceMS) {
            SettingsPorthole(icon: "icon-crit")
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(title)
                    .font(language.machineText)
                    .foregroundStyle(DarkFantasyTheme.machineIvory)
                HStack(spacing: LayoutConstants.space2XS) {
                    ForEach(names.indices, id: \.self) { index in
                        SettingsOptionKey(title: names[index], font: language.machineText, sinks: false,
                                          isOn: vm.graphics.sharpness == index) { vm.graphics.sharpness = index }
                            .accessibilityLabel(title + ", " + names[index])
                    }
                }
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceMS)
        .background { Image(decorative: "settings-key-tall").resizable() }
    }

    /// Which sky hangs over the city and the land outside its wall: the hour's
    /// own, or one the player keeps. Asleep while the weather is off.
    private var skyPlate: some View {
        let title = language("Sky", "Небо")
        let kept = vm.graphics.sky
        let rows: [[CityWeather?]] = [[nil, .skullMoon, .storm], [.bloodMoon, .hexFog, .boneAsh]]
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceMS) {
                SettingsPorthole(icon: "icon-bolt")
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(language.machineText)
                        .foregroundStyle(DarkFantasyTheme.machineIvory)
                    Text(skyName(kept) + language(" · city and world", " · город и мир"))
                        .font(language.machineNote)
                        .foregroundStyle(DarkFantasyTheme.machineNote)
                }
            }
            .accessibilityElement(children: .combine)
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: LayoutConstants.space2XS) {
                    ForEach(rows[row].indices, id: \.self) { column in
                        let choice = rows[row][column]
                        SettingsOptionKey(title: skyKey(choice), font: language.machineText, sinks: false,
                                          isOn: kept == choice) { vm.graphics.sky = choice }
                            .accessibilityLabel(title + ", " + skyName(choice))
                    }
                }
            }
        }
        .padding(LayoutConstants.spaceMS)
        .background {
            // The plate is taller than it was forged: its rim keeps its width.
            Image(decorative: "settings-key-tall")
                .resizable(capInsets: EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20), resizingMode: .stretch)
        }
        .colorMultiply(vm.graphics.weather ? DarkFantasyTheme.machineLit : DarkFantasyTheme.machineAsleep)
        .disabled(!vm.graphics.weather)
    }

    /// What fits on a key.
    private func skyKey(_ sky: CityWeather?) -> String {
        switch sky {
        case .none: language("By hour", "По часам")
        case .skullMoon: language("Moon", "Луна")
        case .storm: language("Storm", "Гроза")
        case .bloodMoon: language("Blood", "Кровь")
        case .hexFog: language("Fog", "Туман")
        case .boneAsh: language("Ash", "Пепел")
        }
    }

    /// The sky's whole name, as the city says it.
    private func skyName(_ sky: CityWeather?) -> String {
        sky.map { language.city($0.name) } ?? language("By the hour", "По часам")
    }

    private func name(_ preset: SettingsViewModel.Preset) -> String {
        switch preset {
        case .battery: language("Battery", "Батарея")
        case .balance: language("Balance", "Баланс")
        case .beauty: language("Beauty", "Красота")
        }
    }

    private var note: String {
        switch vm.preset {
        case .battery: language("Half the frames, softer picture, clear sky. The phone works least.",
                                "Меньше кадров, картинка мягче, без погоды. Нагрузка наименьшая.")
        case .balance: language("Smooth, with full weather. A slightly softer picture.",
                                "Плавно, с погодой. Картинка чуть мягче.")
        case .beauty: language("Everything at its best. The phone works hardest.",
                               "Всё на максимум. Телефон работает в полную силу.")
        case nil: language("Your own mix.", "Твой собственный набор.")
        }
    }
}

// MARK: - Help

struct SettingsHelpPage: View {
    let open: (SettingsPage) -> Void
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // App Store review requires a reachable support contact inside the app.
            SettingsLinkRow(icon: "settings-icon-raven", title: SettingsPage.support.title(language),
                            note: language("A bug, a payment, a question", "Ошибка, оплата, вопрос")) { open(.support) }
            row("settings-icon-eye", language("Privacy policy", "Конфиденциальность"),
                language("What we know about you", "Что мы о тебе знаем"), AppConstants.privacyURL)
            row("settings-icon-contract", language("Terms of service", "Условия"),
                language("The rules of the game", "Правила игры"), AppConstants.termsURL)
        }
    }

    private func row(_ icon: String, _ title: String, _ note: String, _ link: String) -> some View {
        SettingsLinkRow(icon: icon, title: title, note: note, leavesGame: true) {
            if let url = URL(string: link) { UIApplication.shared.open(url) }
        }
    }
}
