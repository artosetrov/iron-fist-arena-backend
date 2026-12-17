import SwiftUI

/// Forge Stage, step 3 — name. The Chronicler checks it in his ledger
/// (`ForgeChroniclerDesk`, 2026-12-17), dice for a random name, other names
/// offered when it is taken, FORGE HERO starts the ceremony.
struct ForgeNamePanel: View {
    @Bindable var vm: OnboardingViewModel
    var nameFocused: FocusState<Bool>.Binding
    let onForge: () -> Void

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            ForgeChroniclerDesk(
                name: vm.characterName,
                availability: vm.nameAvailability,
                compact: nameFocused.wrappedValue
            )
            .animation(MotionConstants.smooth, value: nameFocused.wrappedValue)
            .padding(.bottom, LayoutConstants.spaceXS)

            HStack {
                Text("WHAT DO THEY CALL YOU?")
                    .font(DarkFantasyTheme.uiLabel.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.goldDim)
                Spacer()
                Text("\(vm.characterName.count)/16")
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    TextField(
                        "",
                        text: $vm.characterName,
                        prompt: Text("Hero name").foregroundStyle(DarkFantasyTheme.textTertiary.opacity(0.6))
                    )
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .submitLabel(.done)
                    .focused(nameFocused)
                    .onSubmit { if vm.canProceed { onForge() } }
                    .onChange(of: vm.characterName) { _, newValue in
                        if newValue.count > 16 {
                            vm.characterName = String(newValue.prefix(16))
                        }
                        vm.checkNameAvailability()
                    }
                    .accessibilityLabel("Hero name")

                    statusIcon
                        .frame(width: LayoutConstants.iconLG)
                }
                .padding(.horizontal, LayoutConstants.spaceMD)
                .frame(height: LayoutConstants.touchComfortable)
                .background(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .fill(DarkFantasyTheme.bgTertiary)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .stroke(borderColor, lineWidth: 1.5)
                        .animation(MotionConstants.snappy, value: vm.nameAvailability)
                )

                Button {
                    SFXManager.shared.play(.uiTap)
                    vm.generateRandomName()
                    vm.checkNameAvailability(immediate: true)
                } label: {
                    Image("ui-dice")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                        .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                        .background(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                .fill(DarkFantasyTheme.gold.opacity(0.1))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                .stroke(DarkFantasyTheme.gold.opacity(0.4), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Random name")
            }

            // The Chronicler speaks for the field; under it, his offer when the
            // name is taken, or the rule. One fixed row, so nothing jumps.
            suggestionRow
                .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .leading)
                .animation(MotionConstants.snappy, value: vm.nameAvailability)

            Button(action: onForge) {
                if vm.isCreating {
                    HexPulseLoader.onGold()
                } else {
                    Text("FORGE HERO")
                }
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .disabled(!vm.canProceed || vm.isCreating)
            .padding(.top, LayoutConstants.spaceXS)
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        if vm.characterName.count >= 3 {
            switch vm.nameAvailability {
            case .checking:
                HexPulseLoader(.compact)
                    .scaleEffect(0.85)
            case .available:
                Image(systemName: "checkmark.circle.fill")
                    .font(DarkFantasyTheme.iconMedium)
                    .foregroundStyle(DarkFantasyTheme.success)
            case .taken, .invalid:
                Image(systemName: "xmark.circle.fill")
                    .font(DarkFantasyTheme.iconMedium)
                    .foregroundStyle(DarkFantasyTheme.danger)
            case .idle:
                EmptyView()
            }
        }
    }

    @ViewBuilder
    private var suggestionRow: some View {
        if vm.nameAvailability == .taken, !vm.nameSuggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LayoutConstants.spaceXS) {
                    ForEach(vm.nameSuggestions, id: \.self) { suggestion in
                        Button {
                            SFXManager.shared.play(.uiTap)
                            vm.characterName = suggestion
                            vm.checkNameAvailability(immediate: true)
                        } label: {
                            Text(suggestion)
                                .font(DarkFantasyTheme.buttonLabelCompact)
                                .tracking(0.5)
                                .foregroundStyle(DarkFantasyTheme.goldBright)
                                .padding(.horizontal, LayoutConstants.spaceMS)
                                .frame(height: 36)
                                .background(Capsule().fill(DarkFantasyTheme.bgSecondary))
                                .overlay(Capsule().stroke(DarkFantasyTheme.gold.opacity(0.5), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Use the name \(suggestion)")
                    }
                }
            }
            .transition(.opacity)
        } else {
            Text(vm.characterName.isEmpty ? "3–16 letters or digits. Tap the die for a name worthy of song." : "3–16 letters or digits.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .transition(.opacity)
        }
    }

    private var borderColor: Color {
        switch vm.nameAvailability {
        case .available: DarkFantasyTheme.success
        case .taken, .invalid: DarkFantasyTheme.danger
        default: DarkFantasyTheme.borderSubtle
        }
    }
}
