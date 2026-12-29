import SwiftUI

// MARK: - The machine

/// The four orbs of the settings machine.
enum SettingsTab: Int, CaseIterable, Identifiable {
    case profile, game, sound, graphics

    var id: Int { rawValue }

    func title(_ language: GameLanguage) -> String {
        switch self {
        case .profile: language("Profile", "Профиль")
        case .game: language("Game", "Игра")
        case .sound: language("Sound", "Звук")
        case .graphics: language("Graphics", "Графика")
        }
    }

    var light: Color {
        switch self {
        case .profile: DarkFantasyTheme.machineRed
        case .game: DarkFantasyTheme.machineGreen
        case .sound: DarkFantasyTheme.machineBlue
        case .graphics: DarkFantasyTheme.machineAmber
        }
    }

    fileprivate var orb: String {
        switch self {
        case .profile: "settings-orb-red"
        case .game: "settings-orb-green"
        case .sound: "settings-orb-blue"
        case .graphics: "settings-orb-amber"
        }
    }

    /// The middle of the glass, on the 402-point board.
    fileprivate var place: CGPoint {
        switch self {
        case .profile: CGPoint(x: 70, y: 212)
        case .game: CGPoint(x: 119, y: 131)
        case .sound: CGPoint(x: 283, y: 131)
        case .graphics: CGPoint(x: 332, y: 212)
        }
    }

    /// Where the hand points for it.
    fileprivate var bearing: Double { [-79, -35, 35, 79][rawValue] }
}

/// The alchemical clock at the top of Settings (Art, 2026-12-26: "a mechanism
/// from the Middle Ages, magic, alchemy"): the hero in the middle, four orbs on
/// the rim. Choosing an orb turns the hand, the dial and the two gears.
///
/// Painted for a board 402 points wide; the screen scales it as one piece.
struct SettingsMachine: View {
    static let boardWidth: CGFloat = 402
    static let boardHeight: CGFloat = 382

    @Binding var tab: SettingsTab
    let hero: Character?
    /// An inner page of the lit tab is open: its orb leads back to the tab.
    var isInner = false
    /// A guest's profile orb carries a wax seal until the progress is saved.
    let marksProfile: Bool
    let language: GameLanguage

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var turn: Animation? { reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.62) }

    var body: some View {
        ZStack {
            clockwork
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            portrait
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ForEach(SettingsTab.allCases) { orb($0) }
        }
        .frame(width: Self.boardWidth, height: Self.boardHeight)
        .animation(turn, value: tab)
    }

    // MARK: Clockwork

    private var clockwork: some View {
        ZStack {
            Image("settings-wall")
                .resizable()
                .frame(width: 402, height: 340)
                .position(x: 201, y: 170)
            Image("settings-gear-left")
                .resizable()
                .frame(width: 112, height: 112)
                .rotationEffect(.degrees(Double(tab.rawValue) * 95))
                .position(x: 18, y: 292)
            Image("settings-gear-right")
                .resizable()
                .frame(width: 104, height: 104)
                .rotationEffect(.degrees(Double(tab.rawValue) * -103))
                .position(x: 384, y: 292)
            Image("settings-dial")
                .resizable()
                .frame(width: 292, height: 292)
                .colorMultiply(DarkFantasyTheme.machineShade)
                .rotationEffect(.degrees(Double(tab.rawValue) * -45))
                .position(x: 201, y: 236)
            Image("settings-hand")
                .resizable()
                .frame(width: 25, height: 108)
                .rotationEffect(.degrees(tab.bearing), anchor: .bottom)
                .position(x: 200.5, y: 182)
        }
    }

    // MARK: The hero

    private var portrait: some View {
        ZStack {
            ZStack {
                RadialGradient(colors: [DarkFantasyTheme.bgTertiary, DarkFantasyTheme.loreNight],
                               center: .top, startRadius: 0, endRadius: 110)
                if let hero {
                    AvatarImageView(skinKey: hero.avatar, characterClass: hero.characterClass, size: 132,
                                    deterministicSeed: hero.id, showsFallbackPlate: false)
                        .offset(y: 12)
                } else {
                    Image("icon-settings")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                }
            }
            .frame(width: 112, height: 112)
            .clipShape(Circle())
            Image("settings-portrait-ring")
                .resizable()
                .frame(width: 152, height: 152)
        }
        .position(x: 201, y: 236)
    }

    // MARK: Orbs

    private func orb(_ item: SettingsTab) -> some View {
        let isOn = item == tab
        return Button {
            guard !isOn || isInner else { return }
            SFXManager.shared.play(.uiToggle)
            HapticManager.medium()
            tab = item
        } label: {
            ZStack {
                if isOn {
                    RadialGradient(colors: [item.light.opacity(0.75), item.light.opacity(0.3), .clear],
                                   center: .center, startRadius: 0, endRadius: 82)
                        .frame(width: 170, height: 170)
                        .offset(y: -9)
                        .allowsHitTesting(false)
                }
                Image(decorative: item.orb)
                    .resizable()
                    .colorMultiply(isOn ? DarkFantasyTheme.machineLit : DarkFantasyTheme.machineAsleep)
                    .overlay { if isOn { SettingsBubbles(count: 5).padding(20) } }
                    .frame(width: 76, height: 88)
                    // Art's sign-off with the prototype: the chosen orb swells.
                    .scaleEffect(isOn ? 1.1 : 0.94, anchor: UnitPoint(x: 0.5, y: 0.43))
                    .offset(y: -3)
                Text(item.title(language))
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(DarkFantasyTheme.machineInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, LayoutConstants.spaceSM)
                    .frame(width: 86, height: 26)
                    .background { Image(decorative: "settings-brass-tag").resizable() }
                    .brightness(isOn ? 0.08 : 0)
                    .offset(y: 39)
                if item == .profile, marksProfile {
                    Image(decorative: "lore-seal")
                        .resizable()
                        .frame(width: 26, height: 26)
                        .offset(x: 29, y: -36)
                }
            }
            .frame(width: 88, height: 106)
            .contentShape(Rectangle())
        }
        .buttonStyle(.settingsKey)
        .position(x: item.place.x, y: item.place.y + 9)
        .accessibilityLabel(item.title(language))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Bubbles rising through a coloured liquid. Still with Reduce Motion.
struct SettingsBubbles: View {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion || scenePhase != .active)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for i in 0..<count {
                    let seed = Double(i) * 0.618 + 0.2
                    let phase = (t / (2.2 + seed.truncatingRemainder(dividingBy: 1)) + seed).truncatingRemainder(dividingBy: 1)
                    let x = size.width * seed.truncatingRemainder(dividingBy: 1)
                    let y = size.height * (1 - phase)
                    context.opacity = 0.55 * (1 - phase)
                    context.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: y - 2.5, width: 5, height: 5)),
                                 with: .color(DarkFantasyTheme.machineOnEnamel))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
