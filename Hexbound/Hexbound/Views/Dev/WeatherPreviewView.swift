#if DEBUG
import SwiftUI

// MARK: - The land under every sky, without a server

/// Shows the open world's painting under each of the five skies, near and from afar, and
/// then the Sky plate of Settings, for the pictures of `.github/workflows/weather-pictures.yml`:
///
///     WEATHER_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     WEATHER_PREVIEW=hand    the land only, under the sky Settings keeps: drag it
///
/// The walk keeps one sky after another in Settings and lets go of the last.
struct WeatherPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["WEATHER_PREVIEW"] }

    /// Snow and lava; grass, water and a white ruin.
    private static let places = [CGPoint(x: 700, y: 900), CGPoint(x: 300, y: 1300)]

    @State private var stage = WorldStage()
    @State private var settings = SettingsViewModel()
    @State private var showsSettings = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.worldDark.ignoresSafeArea()
            if showsSettings {
                plate
            } else {
                WorldStageView(stage: stage, pins: Color.clear)
                    .ignoresSafeArea()
            }
        }
        .task {
            stage.onStrike = { _ in SFXManager.shared.play(.thunderRumble) }
            look(at: Self.places[0])
            if Self.mode == "1" { await walk() }
        }
    }

    /// The Graphics page on its iron, as Settings lays it; opened at its end, where the Sky is.
    private var plate: some View {
        ZStack(alignment: .top) {
            Image("settings-panel")
                .resizable(capInsets: EdgeInsets(top: 120, leading: 60, bottom: 60, trailing: 60))
                .accessibilityHidden(true)
            ScrollView {
                SettingsGraphicsPage(vm: settings)
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .padding(.top, LayoutConstants.spaceMD)
                    .padding(.bottom, LayoutConstants.spaceLG)
            }
            .defaultScrollAnchor(.bottom)
            .scrollIndicators(.hidden)
            .padding(.horizontal, 18)
            .padding(.vertical, 25)
        }
        .background(DarkFantasyTheme.loreNight)
    }

    @MainActor private func look(at place: CGPoint) {
        stage.fly(.init(center: place, zoom: 1, duration: 0, cardHeight: 0))
    }

    @MainActor private func walk() async {
        let manager = SettingsManager.shared
        let store = UserDefaults.standard
        // The painting unpacks; the first sky is simply there.
        try? await Task.sleep(for: .seconds(3))
        for weather in CityWeather.allCases {
            manager.graphics.sky = weather
            look(at: Self.places[0])
            // A sky takes three seconds to roll in.
            await stop(weather.name + " snow", after: 5)
            look(at: Self.places[1])
            await stop(weather.name + " water", after: 2)
            stage.showAll(duration: 0)
            await stop(weather.name + " afar", after: 2)
        }
        // The omen: the next strike is his, and it does not burn out. The first one of a
        // storm comes within three seconds, the ones after it within fourteen.
        Omen.test = .held
        manager.graphics.sky = .storm
        look(at: Self.places[1])
        await stop("omen water", after: 18)
        look(at: Self.places[0])
        await stop("omen snow", after: 1)
        stage.showAll(duration: 0)
        await stop("omen afar", after: 1)
        Omen.test = nil

        manager.graphics.weather = false
        look(at: Self.places[1])
        await stop("weather off", after: 2)

        showsSettings = true
        store.set(GameLanguage.en.rawValue, forKey: GameLanguage.storageKey)
        await stop("sky asleep", after: 2)
        manager.graphics.weather = true
        manager.graphics.sky = .bloodMoon
        await stop("sky kept", after: 2)
        store.set(GameLanguage.ru.rawValue, forKey: GameLanguage.storageKey)
        manager.graphics.sky = nil
        await stop("sky by the hour in russian", after: 2)
        store.removeObject(forKey: GameLanguage.storageKey)
        say("end")
    }

    @MainActor private func stop(_ name: String, after seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
        say(name)
        try? await Task.sleep(for: .seconds(2))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
