import SwiftUI

/// Settings, forged (2026-12-21, Art: "make the settings custom, in the game's
/// style"). A dim hall behind; each section an iron panel with a painted icon
/// and an inked title over a forged rail; rows on iron icon plates; volumes on
/// forged bars with a stud knob; confirmations in the game's own modal, not
/// system alerts.
struct SettingsDetailView: View {
    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var vm: SettingsViewModel?
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var deleteConfirmText = ""
    @FocusState private var deleteFieldFocused: Bool

    var body: some View {
        ZStack {
            backdrop

            if let vm {
                ScrollView {
                    VStack(spacing: LayoutConstants.sectionGap) {
                        heroesSection(vm: vm)
                            .staggeredAppear(index: 0)
                        languageSection
                            .staggeredAppear(index: 1)
                        audioSection(vm: vm)
                            .staggeredAppear(index: 2)
                        notificationsSection(vm: vm)
                            .staggeredAppear(index: 3)
                        referralSection
                            .staggeredAppear(index: 4)
                        accountSection(vm: vm)
                            .staggeredAppear(index: 5)
                        legalSection
                            .staggeredAppear(index: 6)
                        if appState.isAdmin {
                            devToolsSection
                                .staggeredAppear(index: 7)
                        }
                        versionLabel
                            .staggeredAppear(index: 8)
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.vertical, LayoutConstants.spaceMD)
                }
                .scrollIndicators(.hidden)
                .transaction { $0.animation = nil }
            }

            if showLogoutConfirm, let vm { logoutModal(vm: vm) }
            if showDeleteConfirm, let vm { deleteModal(vm: vm) }
        }
        .animation(.easeOut(duration: MotionConstants.fast), value: showLogoutConfirm)
        .animation(.easeOut(duration: MotionConstants.fast), value: showDeleteConfirm)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .font(DarkFantasyTheme.gateTitle)
                    .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .onAppear {
            if vm == nil { vm = SettingsViewModel(appState: appState) }
        }
    }

    /// A dim hall: the guild hall painted, under a heavy veil and a vignette,
    /// so the panels carry the light.
    private var backdrop: some View {
        // The colour takes the screen's size; the painting only fills it. A
        // scaled-to-fill image as a ZStack child sized the whole screen to the
        // painting and blew every panel past the edges (2026-12-21).
        DarkFantasyTheme.bgAbyss
            .overlay {
                Image("bg-settings-hall")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.35)
            }
            .overlay {
                RadialGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9)],
                               center: .center, startRadius: 120, endRadius: 560)
            }
            .clipped()
            .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    // MARK: - Heroes

    @ViewBuilder
    private func heroesSection(vm: SettingsViewModel) -> some View {
        forgedSection("Heroes", icon: "icon-switch-char") {
            if appState.userCharacters.count > 1 {
                SettingsLinkRow(icon: "icon-switch-char", title: "Switch Hero",
                                value: appState.currentCharacter?.characterName) {
                    HapticManager.medium()
                    appState.switchToCharacterSelect()
                }
                .accessibilityLabel("Switch to a different hero")
            }
            if appState.userCharacters.count < 5 {
                if appState.userCharacters.count > 1 { EtchedGroove() }
                SettingsLinkRow(icon: "icon-fights", title: "Create New Hero",
                                value: "\(appState.userCharacters.count)/5") {
                    HapticManager.medium()
                    // Straight to the forge; back from it is the gate.
                    appState.switchToCharacterSelect()
                    appState.authPath.append(AppRoute.onboarding)
                }
                .accessibilityLabel("Create a new hero, \(appState.userCharacters.count) of 5 slots used")
            }
        }
    }

    // MARK: - Language

    private var languageSection: some View {
        forgedSection("Language", icon: "dialog-medal-scroll") {
            ForEach(GameLanguage.allCases) { option in
                if option != GameLanguage.allCases.first { EtchedGroove() }
                languageRow(option)
            }
            Text(language("Russian so far: the Book and the talk of the city. The rest is in English.",
                          "На русском пока Книга и разговоры в городе. Остальное на английском."))
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func languageRow(_ option: GameLanguage) -> some View {
        let isChosen = option == language
        return Button {
            guard !isChosen else { return }
            SFXManager.shared.play(.uiToggle)
            HapticManager.selection()
            language = option
        } label: {
            HStack(spacing: LayoutConstants.spaceMS) {
                Text(option.name)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(isChosen ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary)
                if option == .ru {
                    Text(language("in part", "частично"))
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                }
                Spacer(minLength: LayoutConstants.spaceXS)
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .opacity(isChosen ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: LayoutConstants.buttonHeightMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress(0.97))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    // MARK: - Audio

    @ViewBuilder
    private func audioSection(vm: SettingsViewModel) -> some View {
        forgedSection("Audio", icon: "hud-sound-on") {
            SettingsToggleRow(icon: "hud-sound-on", title: "Sound Effects",
                              isOn: Binding(get: { vm.soundEnabled }, set: { vm.soundEnabled = $0 }))
            ForgedSlider(title: "SFX Volume", value: Binding(get: { vm.sfxVolume }, set: { vm.sfxVolume = $0 }))
                .disabled(!vm.soundEnabled)
            EtchedGroove()
            SettingsToggleRow(icon: "hud-quest-keeper", title: "Music",
                              isOn: Binding(get: { vm.musicEnabled }, set: { vm.musicEnabled = $0 }))
            ForgedSlider(title: "Music Volume", value: Binding(get: { vm.bgmVolume }, set: { vm.bgmVolume = $0 }))
                .disabled(!vm.musicEnabled)
            EtchedGroove()
            SettingsToggleRow(icon: "icon-tavern", title: "NPC Voices",
                              isOn: Binding(get: { vm.npcVoiceEnabled }, set: { vm.npcVoiceEnabled = $0 }))
            ForgedSlider(title: "Voice Volume", value: Binding(get: { vm.voiceVolume }, set: { vm.voiceVolume = $0 }))
                .disabled(!vm.npcVoiceEnabled)
        }
    }

    // MARK: - Notifications

    @ViewBuilder
    private func notificationsSection(vm: SettingsViewModel) -> some View {
        forgedSection("Notifications", icon: "hud-inbox") {
            SettingsToggleRow(icon: "hud-inbox", title: "Push Notifications",
                              isOn: Binding(get: { vm.pushNotifications }, set: { vm.pushNotifications = $0 }))
        }
    }

    // MARK: - Referral

    private var referralSection: some View {
        forgedSection(nil, icon: nil) {
            ReferralSectionView()
        }
    }

    // MARK: - Account

    @ViewBuilder
    private func accountSection(vm: SettingsViewModel) -> some View {
        forgedSection("Account", icon: "icon-padlock") {
            VStack(spacing: LayoutConstants.spaceSM) {
                if appState.isGuest {
                    Button { vm.linkAccount() } label: { Text("Link Account") }
                        .buttonStyle(.primary)
                }
                Button {
                    SFXManager.shared.play(.uiOpen)
                    showLogoutConfirm = true
                } label: { Text("Logout") }
                    .buttonStyle(.dangerOutline)
                Button {
                    SFXManager.shared.play(.uiOpen)
                    showDeleteConfirm = true
                } label: { Text("Delete Account") }
                    .buttonStyle(.ghost)
            }
        }
    }

    private func logoutModal(vm: SettingsViewModel) -> some View {
        GameModal(accent: DarkFantasyTheme.danger, dismissOnBackdropTap: true,
                  onDismiss: { showLogoutConfirm = false }) {
            VStack(spacing: LayoutConstants.spaceMD) {
                Text("Leave the realm?")
                    .font(DarkFantasyTheme.gateTitle)
                    .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                    .multilineTextAlignment(.center)
                Text("You will need to sign in again to return to your heroes.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button {
                        SFXManager.shared.play(.uiCancel)
                        showLogoutConfirm = false
                    } label: { Text("Stay") }
                        .buttonStyle(.neutral)
                    Button {
                        showLogoutConfirm = false
                        vm.logout()
                    } label: { Text("Logout") }
                        .buttonStyle(.dangerOutline)
                }
            }
        }
        .zIndex(ZLayer.modal)
    }

    private func deleteModal(vm: SettingsViewModel) -> some View {
        let armed = deleteConfirmText.trimmingCharacters(in: .whitespaces).uppercased() == "DELETE"
        return GameModal(accent: DarkFantasyTheme.danger, dismissOnBackdropTap: false, dismissOnSwipeDown: false,
                         onDismiss: closeDelete) {
            VStack(spacing: LayoutConstants.spaceMD) {
                Text("Delete account")
                    .font(DarkFantasyTheme.gateTitle)
                    .foregroundStyle(DarkFantasyTheme.danger)
                    .multilineTextAlignment(.center)
                Text("Every hero, item and coin is destroyed forever. This cannot be undone.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                TextField("", text: $deleteConfirmText,
                          prompt: Text("Type DELETE").foregroundStyle(DarkFantasyTheme.textTertiary))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.center)
                    .focused($deleteFieldFocused)
                    .forgedInput(focused: deleteFieldFocused)
                    .accessibilityLabel("Type DELETE to confirm")
                VStack(spacing: LayoutConstants.spaceSM) {
                    Button {
                        let go = armed
                        closeDelete()
                        if go { Task { await vm.deleteAccount() } }
                    } label: { Text("Delete Forever") }
                        .buttonStyle(.danger)
                        .disabled(!armed)
                        .opacity(armed ? 1 : 0.45)
                    Button {
                        SFXManager.shared.play(.uiCancel)
                        closeDelete()
                    } label: { Text("Keep my account") }
                        .buttonStyle(.neutral)
                }
            }
        }
        .zIndex(ZLayer.modal)
    }

    private func closeDelete() {
        deleteFieldFocused = false
        deleteConfirmText = ""
        showDeleteConfirm = false
    }

    // MARK: - Dev Tools (admin-only, gated by appState.isAdmin)

    private var devToolsSection: some View {
        forgedSection("Developer Tools", icon: "icon-dev-panel") {
            SettingsLinkRow(icon: "icon-design-system", title: "Screen Catalog") {
                appState.mainPath.append(AppRoute.screenCatalog)
            }
            EtchedGroove()
            SettingsLinkRow(icon: "icon-dungeons", title: "Dungeon Map Editor") {
                appState.mainPath.append(AppRoute.dungeonMapEditor)
            }
        }
    }

    // MARK: - Legal

    private var legalSection: some View {
        forgedSection("Legal", icon: "icon-protection-scroll") {
            SettingsLinkRow(icon: "icon-shield", title: "Privacy Policy", external: true) {
                open(AppConstants.privacyURL)
            }
            .accessibilityLabel("Open privacy policy")
            EtchedGroove()
            SettingsLinkRow(icon: "icon-protection-scroll", title: "Terms of Service", external: true) {
                open(AppConstants.termsURL)
            }
            .accessibilityLabel("Open terms of service")
            EtchedGroove()
            // App Store review requires a reachable support contact inside the app.
            SettingsLinkRow(icon: "hud-quest-keeper", title: "Help & Support", external: true) {
                open(AppConstants.supportURL)
            }
            .accessibilityLabel("Open help and support")
        }
    }

    private func open(_ link: String) {
        if let url = URL(string: link) { UIApplication.shared.open(url) }
    }

    private var versionLabel: some View {
        ForgedTag(text: "Hexbound v\(AppConstants.appVersion) (\(AppConstants.buildNumber))",
                  ink: DarkFantasyTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Section

    /// An iron panel: painted icon and inked title over a forged rail, then the rows.
    @ViewBuilder
    private func forgedSection<Content: View>(_ title: String?, icon: String?,
                                              @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            if let title {
                HStack(spacing: LayoutConstants.spaceSM) {
                    if let icon {
                        Image(decorative: icon)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                    }
                    Text(title)
                        .font(DarkFantasyTheme.gateTitle.weight(.regular))
                        .foregroundStyle(DarkFantasyTheme.gateTitleGold)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                }
                ForgedDivider(showsBoss: false, railHeight: 6)
                    .padding(.bottom, LayoutConstants.space2XS)
            }
            content()
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.vertical, LayoutConstants.spaceMD + LayoutConstants.space2XS)
        .forgedPanel()
    }
}

// MARK: - Rows

/// A painted icon on an iron plate.
private struct SettingsIcon: View {
    let asset: String
    var body: some View {
        ForgedIconPlate(kind: .iron)
            .frame(width: 38, height: 38)
            .overlay {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 24, height: 24)
            }
    }
}

/// A row that goes somewhere: icon, title, an optional value on an iron tab,
/// and a gold chevron (or the outward arrow for a web page).
private struct SettingsLinkRow: View {
    let icon: String
    let title: String
    var value: String? = nil
    var external = false
    let action: () -> Void

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            action()
        } label: {
            HStack(spacing: LayoutConstants.spaceMS) {
                SettingsIcon(asset: icon)
                Text(title)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: LayoutConstants.spaceXS)
                if let value {
                    ForgedTag(text: value, ink: DarkFantasyTheme.goldBright, height: 24)
                }
                Image(systemName: external ? "arrow.up.right" : "chevron.right")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(DarkFantasyTheme.gold)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: LayoutConstants.buttonHeightMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress(0.97))
    }
}

/// An icon, a title and the forged switch.
private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: LayoutConstants.spaceMS) {
                SettingsIcon(asset: icon)
                    .opacity(isOn ? 1 : 0.55)
                Text(title)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .toggleStyle(.forged)
        .accessibilityLabel(title)
    }
}

/// A volume on a forged bar with the round stud as its knob. Drag anywhere on
/// the bar; a tick every 10%. VoiceOver adjusts it in steps of 10.
struct ForgedSlider: View {
    let title: String
    /// 0…100.
    @Binding var value: Double

    @Environment(\.isEnabled) private var isEnabled
    @State private var dragging = false

    private let barHeight: CGFloat = 18
    private let knob: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack {
                Text(title)
                    .font(DarkFantasyTheme.caption.weight(.semibold))
                    .tracking(1)
                    .textCase(.uppercase)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer()
                Text("\(Int(value.rounded()))%")
                    .font(DarkFantasyTheme.itemSlotTab)
                    .monospacedDigit()
                    .foregroundStyle(dragging ? DarkFantasyTheme.goldBright : DarkFantasyTheme.gold)
            }
            GeometryReader { geo in
                let track = max(geo.size.width - knob, 1)
                let f = CGFloat(max(0, min(100, value)) / 100)
                ZStack(alignment: .leading) {
                    ForgedProgressBar(fraction: Double(f), height: barHeight)
                        .padding(.horizontal, knob / 2 - 4)
                        .frame(maxHeight: .infinity)
                    ForgedIconPlate(kind: .round, state: dragging ? .pressed : .normal)
                        .frame(width: knob, height: knob)
                        .shadow(color: dragging ? DarkFantasyTheme.goldGlow : DarkFantasyTheme.bgAbyss.opacity(0.7),
                                radius: dragging ? 8 : 2, y: dragging ? 0 : 1)
                        .offset(x: f * track)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { g in
                            if !dragging { dragging = true; HapticManager.light() }
                            let new = Double(max(0, min(1, (g.location.x - knob / 2) / track))) * 100
                            if Int(new / 10) != Int(value / 10) { HapticManager.selection() }
                            value = new
                        }
                        .onEnded { _ in
                            dragging = false
                            SFXManager.shared.play(.uiToggle)
                        }
                )
            }
            .frame(height: knob + 6)
        }
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int(value.rounded())) percent")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: value = min(100, value + 10)
            case .decrement: value = max(0, value - 10)
            @unknown default: break
            }
        }
    }
}
