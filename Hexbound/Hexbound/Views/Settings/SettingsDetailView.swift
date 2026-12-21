import SwiftUI

struct SettingsDetailView: View {
    @Environment(AppState.self) private var appState
    @State private var vm: SettingsViewModel?
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var deleteConfirmText = ""

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            if let vm {
                ScrollView {
                    VStack(spacing: LayoutConstants.sectionGap) {
                        heroesSection(vm: vm)
                            .staggeredAppear(index: 0)
                        audioSection(vm: vm)
                            .staggeredAppear(index: 1)
                        notificationsSection(vm: vm)
                            .staggeredAppear(index: 2)
                        referralSection
                            .staggeredAppear(index: 3)
                        accountSection(vm: vm)
                            .staggeredAppear(index: 4)
                        legalSection
                            .staggeredAppear(index: 5)
                        if appState.isAdmin {
                            devToolsSection
                                .staggeredAppear(index: 6)
                        }
                        versionLabel
                            .staggeredAppear(index: 7)
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.vertical, LayoutConstants.spaceMD)
                }
                .transaction { $0.animation = nil }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .onAppear {
            if vm == nil { vm = SettingsViewModel(appState: appState) }
        }
    }

    // MARK: - Audio

    @ViewBuilder
    private func audioSection(vm: SettingsViewModel) -> some View {
        settingsCard {
            sectionHeader("Audio")

            toggleRow("Sound Effects", isOn: Binding(
                get: { vm.soundEnabled },
                set: { vm.soundEnabled = $0 }
            ))

            toggleRow("Music", isOn: Binding(
                get: { vm.musicEnabled },
                set: { vm.musicEnabled = $0 }
            ))

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text("Music Volume")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Slider(
                        value: Binding(
                            get: { vm.bgmVolume },
                            set: { vm.bgmVolume = $0 }
                        ),
                        in: 0...100
                    )
                    .tint(DarkFantasyTheme.gold)

                    Text("\(Int(vm.bgmVolume))%")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(width: 40)
                }
            }

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text("SFX Volume")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Slider(
                        value: Binding(
                            get: { vm.sfxVolume },
                            set: { vm.sfxVolume = $0 }
                        ),
                        in: 0...100
                    )
                    .tint(DarkFantasyTheme.gold)

                    Text("\(Int(vm.sfxVolume))%")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(width: 40)
                }
            }

            toggleRow("NPC Voices", isOn: Binding(
                get: { vm.npcVoiceEnabled },
                set: { vm.npcVoiceEnabled = $0 }
            ))

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text("Voice Volume")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)

                HStack(spacing: LayoutConstants.spaceSM) {
                    Slider(
                        value: Binding(
                            get: { vm.voiceVolume },
                            set: { vm.voiceVolume = $0 }
                        ),
                        in: 0...100
                    )
                    .tint(DarkFantasyTheme.gold)

                    Text("\(Int(vm.voiceVolume))%")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(width: 40)
                }
            }
        }
    }

    // MARK: - Notifications

    @ViewBuilder
    private func notificationsSection(vm: SettingsViewModel) -> some View {
        settingsCard {
            sectionHeader("Notifications")

            toggleRow("Push Notifications", isOn: Binding(
                get: { vm.pushNotifications },
                set: { vm.pushNotifications = $0 }
            ))
        }
    }

    // MARK: - Account

    // MARK: - Heroes

    @ViewBuilder
    private func heroesSection(vm: SettingsViewModel) -> some View {
        settingsCard {
            sectionHeader("Heroes")

            // Switch Hero
            if appState.userCharacters.count > 1 {
                Button {
                    HapticManager.medium()
                    SFXManager.shared.play(.uiTap)
                    appState.switchToCharacterSelect()
                } label: {
                    HStack {
                        Image(systemName: "arrow.left.arrow.right")
                            .foregroundStyle(DarkFantasyTheme.gold)
                        Text("Switch Hero")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                        Spacer()
                        if let name = appState.currentCharacter?.characterName {
                            Text(name)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                        }
                        Image(systemName: "chevron.right")
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                    }
                    .frame(height: LayoutConstants.buttonHeightMD)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress(0.97))
                .accessibilityLabel("Switch to a different hero")
            }

            // Create New Hero
            if appState.userCharacters.count < 5 {
                Button {
                    HapticManager.medium()
                    SFXManager.shared.play(.uiTap)
                    // Go to character selection which has the create button
                    appState.switchToCharacterSelect()
                } label: {
                    HStack {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(DarkFantasyTheme.gold)
                        Text("Create New Hero")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                        Spacer()
                        Text("\(appState.userCharacters.count)/5")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                    }
                    .frame(height: LayoutConstants.buttonHeightMD)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress(0.97))
                .accessibilityLabel("Create a new hero, \(appState.userCharacters.count) of 5 slots used")
            }
        }
    }

    // MARK: - Referral

    private var referralSection: some View {
        settingsCard {
            ReferralSectionView()
        }
    }

    // MARK: - Account

    @ViewBuilder
    private func accountSection(vm: SettingsViewModel) -> some View {
        settingsCard {
            sectionHeader("Account")

            // Link Account (guest → full account)
            if appState.isGuest {
                Button {
                    vm.linkAccount()
                } label: {
                    Text("Link Account")
                }
                .buttonStyle(.neutral)
            }

            // Logout — with confirmation
            Button {
                showLogoutConfirm = true
            } label: {
                Text("Logout")
            }
            .buttonStyle(.dangerOutline)
            .alert("Logout", isPresented: $showLogoutConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Logout", role: .destructive) { vm.logout() }
            } message: {
                Text("Are you sure you want to log out?")
            }

            // Delete Account — App Store requirement
            Button {
                showDeleteConfirm = true
            } label: {
                Text("Delete Account")
            }
            .buttonStyle(.ghost)
            .alert("Delete Account", isPresented: $showDeleteConfirm) {
                TextField("Type DELETE to confirm", text: $deleteConfirmText)
                Button("Cancel", role: .cancel) { deleteConfirmText = "" }
                Button("Delete Forever", role: .destructive) {
                    if deleteConfirmText == "DELETE" {
                        Task { await vm.deleteAccount() }
                    }
                    deleteConfirmText = ""
                }
            } message: {
                Text("This will permanently delete your account and all game data. This action cannot be undone. Type DELETE to confirm.")
            }
        }
    }

    // MARK: - Dev Tools (admin-only, gated by appState.isAdmin)

    private var devToolsSection: some View {
        settingsCard {
            sectionHeader("Developer Tools")

            Button {
                appState.mainPath.append(AppRoute.screenCatalog)
            } label: {
                HStack {
                    Image(systemName: "rectangle.stack.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Screen Catalog")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))

            Button {
                appState.mainPath.append(AppRoute.hubEditor)
            } label: {
                HStack {
                    GameGlyph("map.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Hub Map Editor")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))

            Button {
                appState.mainPath.append(AppRoute.dungeonMapEditor)
            } label: {
                HStack {
                    GameGlyph("map.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Dungeon Map Editor")
                        .font(DarkFantasyTheme.body)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))
        }
    }

    // MARK: - Version

    // MARK: - Legal

    private var legalSection: some View {
        settingsCard {
            sectionHeader("Legal")

            Button {
                if let url = URL(string: AppConstants.privacyURL) {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Privacy Policy")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))
            .accessibilityLabel("Open privacy policy")

            Button {
                if let url = URL(string: AppConstants.termsURL) {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack {
                    Image(systemName: "doc.text.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Terms of Service")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))
            .accessibilityLabel("Open terms of service")

            // App Store review requires a reachable support contact inside the app.
            Button {
                if let url = URL(string: AppConstants.supportURL) {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack {
                    Image(systemName: "questionmark.circle.fill")
                        .foregroundStyle(DarkFantasyTheme.gold)
                    Text("Help & Support")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                }
                .frame(height: LayoutConstants.buttonHeightMD)
                .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress(0.97))
            .accessibilityLabel("Open help and support")
        }
    }

    private var versionLabel: some View {
        Text("Hexbound v\(AppConstants.appVersion) (\(AppConstants.buildNumber))")
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Helpers

    @ViewBuilder
    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            content()
        }
        .padding(LayoutConstants.cardPadding)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.cardRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.cardRadius, topHighlight: 0.08, bottomShadow: 0.12)
        .innerBorder(cornerRadius: LayoutConstants.cardRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: DarkFantasyTheme.borderMedium.opacity(0.2), length: 12, thickness: 1.5)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.3), radius: 4, y: 2)
    }

    @ViewBuilder
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(DarkFantasyTheme.cardTitle)
            .foregroundStyle(DarkFantasyTheme.gold)
    }

    @ViewBuilder
    private func toggleRow(_ label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
        }
        .toggleStyle(.forged)
        .tint(DarkFantasyTheme.gold)
        .accessibilityLabel(label)
        .accessibilityValue(isOn.wrappedValue ? "enabled" : "disabled")
        .accessibilityAddTraits(.isToggle)
    }
}
