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
                Text(tr("What Do They Call You?", "Как тебя зовут?"))
                    .font(DarkFantasyTheme.uiLabel.weight(.semibold))
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.goldDim)
                Spacer()
                Text("\(vm.characterName.count)/16")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    TextField(
                        "",
                        text: $vm.characterName,
                        prompt: Text(tr("Hero name", "Имя героя")).foregroundStyle(DarkFantasyTheme.textTertiary.opacity(0.6))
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
                // The kit's forged panel; the name's verdict is the light round it.
                .forgedPanel(small: true, glow: borderColor.opacity(0.7))
                .animation(MotionConstants.snappy, value: vm.nameAvailability)

                Button {
                    SFXManager.shared.play(.uiTap)
                    vm.generateRandomName()
                    vm.checkNameAvailability(immediate: true)
                } label: {
                    Image("ui-dice")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                }
                .buttonStyle(.forgedIcon(.gold, size: LayoutConstants.touchComfortable))
                .accessibilityLabel("Random name")
            }

            // The Chronicler speaks for the field; under it, his offer when the
            // name is taken, or the rule. One fixed row, so nothing jumps.
            suggestionRow
                .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36, alignment: .leading)
                .animation(MotionConstants.snappy, value: vm.nameAvailability)

            Button(action: onForge) {
                Text(tr("Forge Hero", "Выковать героя"))
            }
            .buttonStyle(.primary(enabled: vm.canProceed))
            .buttonLoading(vm.isCreating)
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
                GameGlyph("checkmark.circle.fill")
                    .font(DarkFantasyTheme.iconMedium)
                    .foregroundStyle(DarkFantasyTheme.success)
            case .taken, .invalid:
                GameGlyph("xmark.circle.fill")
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
                            vm.characterName = suggestion
                            vm.checkNameAvailability(immediate: true)
                        } label: {
                            Text(suggestion)
                        }
                        .buttonStyle(.compactOutline(color: DarkFantasyTheme.goldBright))
                        .accessibilityLabel("Use the name \(suggestion)")
                    }
                }
            }
            .transition(.opacity)
        } else {
            Text(vm.characterName.isEmpty ? tr("3–16 letters or digits. Tap the die for a name worthy of song.", "3–16 букв или цифр. Нажми на кость, и выпадет имя, достойное песни.") : tr("3–16 letters or digits.", "3–16 букв или цифр."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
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
