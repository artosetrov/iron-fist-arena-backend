import SwiftUI

// MARK: - Letters

/// Headings and plates are lettered like the Library: Pirata in English, Ruslan
/// in Russian. Rows and small print are Oswald in both (no serifs here).
extension GameLanguage {
    var machineText: Font { DarkFantasyTheme.machineText }
    var machineNote: Font { DarkFantasyTheme.machineNoteFace }
    var machineHeading: Font { self == .en ? DarkFantasyTheme.title : DarkFantasyTheme.sectionCyrillic }
    var machineButton: Font { self == .en ? DarkFantasyTheme.section : DarkFantasyTheme.loreRowCyrillic }
    var machineOption: Font { self == .en ? DarkFantasyTheme.loreRow : DarkFantasyTheme.loreSpineCyrillic }
    /// Ruslan sits high in its line.
    var machineSink: CGFloat { self == .en ? 0 : LayoutConstants.spaceXS }
}

/// Pressed iron goes dim. No sound: each control has its own.
struct SettingsKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension ButtonStyle where Self == SettingsKeyStyle {
    static var settingsKey: SettingsKeyStyle { SettingsKeyStyle() }
}

struct SettingsHeading: View {
    let text: String
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(language.machineHeading)
            .foregroundStyle(DarkFantasyTheme.machineGilt)
            .shadow(color: DarkFantasyTheme.loreNight, radius: 0, y: 2)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Small print between the keys.
struct SettingsNote: View {
    let text: String
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(language.machineNote)
            .foregroundStyle(DarkFantasyTheme.machineNote)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Buttons

/// A brass or red-enamel plate with cut letters.
struct SettingsPlateButton: View {
    enum Plate { case brassWide, brassHalf, brassSmall, enamel }

    let title: String
    var plate: Plate = .brassWide
    let action: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @Environment(\.isEnabled) private var isEnabled

    private var asset: String {
        switch plate {
        case .brassWide: "settings-brass-wide"
        case .brassHalf: "settings-brass-half"
        case .brassSmall: "settings-brass-small"
        case .enamel: "settings-enamel-wide"
        }
    }

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            action()
        } label: {
            Text(title)
                .font(language.machineButton)
                .foregroundStyle(plate == .enamel ? DarkFantasyTheme.machineOnEnamel : DarkFantasyTheme.machineInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, language.machineSink)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background { Image(decorative: asset).resizable() }
                .contentShape(Rectangle())
        }
        .buttonStyle(.settingsKey)
        .colorMultiply(isEnabled ? DarkFantasyTheme.machineLit : DarkFantasyTheme.machineAsleep)
    }
}

/// One of a few answers: an iron key, brass when it is the one.
struct SettingsOptionKey: View {
    enum Size { case small, option, half }

    let title: String
    var size: Size = .option
    var font: Font? = nil
    var sinks = true
    let isOn: Bool
    let action: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private var asset: String {
        let base = switch size {
        case .small: "settings-key-small"
        case .option: "settings-key-option"
        case .half: "settings-key-half"
        }
        return isOn ? base + "-lit" : base
    }

    var body: some View {
        Button {
            guard !isOn else { return }
            SFXManager.shared.play(.uiToggle)
            HapticManager.selection()
            action()
        } label: {
            Text(title)
                .font(font ?? language.machineOption)
                .foregroundStyle(isOn ? DarkFantasyTheme.machineInk : DarkFantasyTheme.machineIvory)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, sinks ? language.machineSink : 0)
                .padding(.horizontal, LayoutConstants.spaceSM)
                .frame(maxWidth: .infinity)
                .frame(height: size == .half ? 54 : 50)
                .background { Image(decorative: asset).resizable() }
                .contentShape(Rectangle())
        }
        .buttonStyle(.settingsKey)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A line to write on: a code, the word that deletes an account, an address.
struct SettingsField: View {
    let prompt: String
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    var isEmail = false

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(DarkFantasyTheme.machineNote))
            .font(text.isEmpty ? language.machineNote : DarkFantasyTheme.numeral)
            .foregroundStyle(DarkFantasyTheme.machineIvory)
            .textInputAutocapitalization(isEmail ? .never : .characters)
            .keyboardType(isEmail ? .emailAddress : .default)
            .textContentType(isEmail ? .emailAddress : nil)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused(isFocused)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .frame(height: 54)
            .background {
                if isEmail {
                    // The whole width: the half key's rim would be stretched under the words.
                    Image(decorative: "settings-key-tall")
                        .resizable(capInsets: EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20), resizingMode: .stretch)
                } else {
                    Image(decorative: "settings-key-half").resizable()
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused.wrappedValue = true }
            .accessibilityLabel(prompt)
    }
}

// MARK: - Rows

/// An icon behind the glass of a porthole.
struct SettingsPorthole: View {
    let icon: String
    var isDead = false

    var body: some View {
        Image(icon)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 32, height: 32)
            .opacity(isDead ? 0.5 : 1)
            .frame(width: 48, height: 48)
            .background {
                Circle().fill(DarkFantasyTheme.titleInk).padding(2)
                Image(decorative: "settings-porthole").resizable()
            }
            .overlay { if isDead { SettingsCross().padding(11) } }
            .accessibilityHidden(true)
    }
}

private struct SettingsCross: View {
    var body: some View {
        Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 26, y: 26))
            path.move(to: CGPoint(x: 26, y: 0))
            path.addLine(to: CGPoint(x: 0, y: 26))
        }
        .stroke(DarkFantasyTheme.machineCross, style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }
}

/// The face of a row: porthole, words, whatever stands at the end.
struct SettingsRowFace<Trailing: View>: View {
    let icon: String
    let title: String
    var note: String? = nil
    var ink: Color = DarkFantasyTheme.machineIvory
    @ViewBuilder let trailing: () -> Trailing

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            SettingsPorthole(icon: icon)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(language.machineText)
                    .foregroundStyle(ink)
                if let note {
                    Text(note)
                        .font(language.machineNote)
                        .foregroundStyle(DarkFantasyTheme.machineNote)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.leading, LayoutConstants.spaceMS)
        .padding(.trailing, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        // A title and a note in Oswald are 53.4 pt by their line boxes, 69.4
        // with the padding: every row is 70, with a note or without. The
        // lines keep their boxes (a row may wrap), nothing is squeezed.
        .frame(minHeight: 70)
        .background { Image(decorative: "settings-key-row").resizable() }
        .contentShape(Rectangle())
    }
}

/// A row that leads somewhere.
struct SettingsLinkRow: View {
    let icon: String
    let title: String
    var note: String? = nil
    var ink: Color = DarkFantasyTheme.machineIvory
    /// Opens outside the game.
    var leavesGame = false
    let action: () -> Void

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            action()
        } label: {
            SettingsRowFace(icon: icon, title: title, note: note, ink: ink) {
                GameGlyph(leavesGame ? "arrow.up.right" : "chevron.right")
                    .font(DarkFantasyTheme.iconMedium.weight(.heavy))
                    .foregroundStyle(DarkFantasyTheme.machineGilt)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.settingsKey)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(leavesGame ? .isLink : [])
    }
}

/// A row with a lever; the whole row throws it.
struct SettingsLeverRow: View {
    let icon: String
    let title: String
    var note: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Button {
            SFXManager.shared.play(.uiToggle)
            isOn.toggle()
        } label: {
            SettingsRowFace(icon: icon, title: title, note: note) { SettingsLever(isOn: isOn) }
        }
        .buttonStyle(.settingsKey)
        .accessibilityElement(children: .combine)
        .modifier(SettingsSwitchVoice(isOn: isOn))
    }
}

/// A section's own lever, beside its heading.
struct SettingsLeverHeading: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Button {
            SFXManager.shared.play(.uiToggle)
            isOn.toggle()
        } label: {
            HStack {
                SettingsHeading(title)
                Spacer(minLength: LayoutConstants.spaceSM)
                SettingsLever(isOn: isOn)
            }
            .padding(.leading, LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceMS)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.settingsKey)
        .accessibilityElement(children: .combine)
        .modifier(SettingsSwitchVoice(isOn: isOn))
    }
}

private struct SettingsLever: View {
    let isOn: Bool

    var body: some View {
        Image(isOn ? "settings-lever-on" : "settings-lever-off")
            .resizable()
            .frame(width: 92, height: 34)
            .accessibilityHidden(true)
    }
}

private struct SettingsSwitchVoice: ViewModifier {
    let isOn: Bool
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    func body(content: Content) -> some View {
        content
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(isOn ? language("On", "Включено") : language("Off", "Выключено"))
    }
}

// MARK: - Sound

/// One sound: tap the name to silence it, turn the valve for the level. The
/// tube fills with its own liquid; a silenced one keeps its level.
struct SettingsVolume: View {
    let icon: String
    let title: String
    let liquid: [Color]
    let isHeard: Bool
    /// 0…1.
    let level: Double
    let onTap: () -> Void
    let onTurn: (Double) -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var isTurning = false

    private static let wheel: CGFloat = 42
    private var percent: Int { Int((level * 100).rounded()) }
    private var off: String { language("off", "выкл") }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                SFXManager.shared.play(.uiToggle)
                HapticManager.selection()
                onTap()
            } label: {
                HStack(spacing: LayoutConstants.spaceMS) {
                    SettingsPorthole(icon: icon, isDead: !isHeard)
                    Text(title)
                        .font(language.machineText)
                        .foregroundStyle(DarkFantasyTheme.machineIvory)
                    Spacer(minLength: LayoutConstants.spaceSM)
                    Text(isHeard ? "\(percent)%" : off)
                        .font(isHeard ? DarkFantasyTheme.numeral : language.machineText)
                        .monospacedDigit()
                        .foregroundStyle(DarkFantasyTheme.machineGilt)
                }
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.settingsKey)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .modifier(SettingsSwitchVoice(isOn: isHeard))

            GeometryReader { geo in tube(width: geo.size.width) }
                .frame(height: Self.wheel)
                .opacity(isHeard ? 1 : 0.45)
                .accessibilityElement()
                .accessibilityLabel(title + ", " + language("volume", "громкость"))
                .accessibilityValue("\(percent)%")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: onTurn(level + 0.1)
                    case .decrement: onTurn(level - 0.1)
                    @unknown default: break
                    }
                }
        }
        .padding(.horizontal, 14)
        .padding(.top, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceMS)
        .background { Image(decorative: "settings-key-tall").resizable() }
    }

    private func tube(width: CGFloat) -> some View {
        let run = max(width - Self.wheel, 1)
        let filled = run * min(max(level, 0), 1)
        return ZStack(alignment: .leading) {
            Image(decorative: "settings-tube")
                .resizable()
                .frame(width: width, height: 36)
            LinearGradient(colors: liquid, startPoint: .top, endPoint: .bottom)
                .overlay { SettingsBubbles(count: 7) }
                .frame(width: filled, height: 22)
                .clipped()
                .offset(x: Self.wheel / 2)
            Image(decorative: "settings-valve")
                .resizable()
                .frame(width: Self.wheel, height: Self.wheel)
                .rotationEffect(.degrees(level * 540))
                .shadow(color: isTurning ? DarkFantasyTheme.goldGlow : DarkFantasyTheme.bgAbyss, radius: isTurning ? 8 : 2, y: 1)
                .offset(x: filled)
        }
        .frame(width: width, height: Self.wheel)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    isTurning = true
                    let new = min(max((drag.location.x - Self.wheel / 2) / run, 0), 1)
                    // A tooth of the valve every tenth.
                    if Int(new * 10) != Int(level * 10) { HapticManager.selection() }
                    onTurn(new)
                }
                .onEnded { _ in
                    isTurning = false
                    SFXManager.shared.play(.uiToggle)
                }
        )
    }
}

// MARK: - Graphics

/// The city under glass, as the chosen settings draw it.
struct SettingsGlassView: View {
    let sharpness: Int
    let weather: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Image(["settings-view-low", "settings-view-mid", "settings-view-high"][min(max(sharpness, 0), 2)])
            .resizable()
            .aspectRatio(342.0 / 136.0, contentMode: .fit)
            .overlay {
                if weather {
                    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { context, size in Self.storm(context, size: size, at: t) }
                    }
                    .padding(11)
                    .clipped()
                }
            }
            .accessibilityHidden(true)
    }

    private static func storm(_ context: GraphicsContext, size: CGSize, at t: Double) {
        var rain = context
        rain.opacity = 0.35
        for i in 0..<34 {
            let seed = Double(i) * 0.618
            let phase = (t * 1.7 + seed * 3.1).truncatingRemainder(dividingBy: 1)
            let x = size.width * seed.truncatingRemainder(dividingBy: 1)
            let y = (size.height + 20) * phase - 20
            var drop = Path()
            drop.move(to: CGPoint(x: x, y: y))
            drop.addLine(to: CGPoint(x: x - 3, y: y + 16))
            rain.stroke(drop, with: .color(DarkFantasyTheme.machineRain), lineWidth: 1)
        }
        var sparks = context
        sparks.blendMode = .plusLighter
        for i in 0..<9 {
            let seed = Double(i) * 0.377 + 0.1
            let phase = (t / (2.5 + seed.truncatingRemainder(dividingBy: 1)) + seed).truncatingRemainder(dividingBy: 1)
            let x = size.width * (seed * 2.3).truncatingRemainder(dividingBy: 1)
            let y = size.height * (1 - 0.7 * phase)
            sparks.opacity = 1 - phase
            sparks.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 2, width: 4, height: 4)),
                        with: .color(DarkFantasyTheme.loreCandle))
        }
    }
}
