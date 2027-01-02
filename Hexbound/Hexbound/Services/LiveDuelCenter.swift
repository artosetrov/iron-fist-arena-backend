//
//  LiveDuelCenter.swift
//  Hexbound
//
//  Live duels (docs/06_game_systems/LIVE_DUELS.md): the app's "I am in the city"
//  to the server, and whoever calls the hero to a table right now.
//
//  There is no socket. While the hero is free (no duel on the screen) the app
//  says it is here every few seconds, and the answer names the calls that ring:
//  a duel that keeps his chair, or a challenge sent a moment ago by somebody
//  still waiting. The hub shows the first one under the hero's widget
//  (`LiveCallBanner`); on any other screen it comes down on the ribbon.
//

import SwiftUI

@MainActor
@Observable
final class LiveDuelCenter {
    static let shared = LiveDuelCenter()
    private init() {}

    /// What rings now, the most urgent first, without what the player has answered.
    private(set) var calls: [LiveCall] = []
    /// When each call stops ringing, by this device's clock.
    private(set) var until: [String: Date] = [:]
    /// Duel screens that are up: nobody is called to another table meanwhile.
    private(set) var fightsOpen = 0

    /// Seconds between two "I am here" (the server sets it).
    @ObservationIgnored private(set) var beat: Double = 5
    @ObservationIgnored private var heroId: String?
    /// Calls the player has taken up, put off or let burn out.
    @ObservationIgnored private var answered: Set<String> = []
    /// Calls that have already sounded.
    @ObservationIgnored private var announced: Set<String> = []
    /// An older server has no such route: nothing is asked again this session.
    @ObservationIgnored private var isUnsupported = false
    /// The game's cache, for the challenge list a taken-up call leaves.
    @ObservationIgnored private weak var cache: GameDataCache?

    /// The call the hub shows.
    var call: LiveCall? { calls.first }

    /// A duel screen came up: what rang is over, and the hero is not "free" until it goes.
    func fightOpened() {
        fightsOpen += 1
        if !calls.isEmpty { calls = [] }
        until = [:]
    }

    func fightClosed() {
        fightsOpen = max(0, fightsOpen - 1)
    }

    // MARK: - Presence

    /// One "I am here". Quiet on failure: the next beat tells.
    func tick(appState: AppState, cache: GameDataCache) async {
        // Live duels are dice duels: with those switched off nobody is called.
        guard !isUnsupported, fightsOpen == 0, appState.currentScreen == .game,
              cache.interactiveCombatEnabled, !appState.interactiveCombatLocallyDisabled,
              let hero = appState.currentCharacter else {
            if !calls.isEmpty { calls = [] }
            return
        }
        // The first lesson is not the time for a stranger's call.
        guard !GuideManager.shared.isRunning else { return }
        self.cache = cache
        if heroId != hero.id {
            heroId = hero.id
            answered = []
            announced = []
            calls = []
            until = [:]
        }
        do {
            let answer: LivePresenceResponse = try await APIClient.shared.post(
                APIEndpoints.pvpLivePresence, body: LivePresenceRequest(characterId: hero.id))
            guard hero.id == appState.currentCharacter?.id, fightsOpen == 0 else { return }
            take(answer, appState: appState)
        } catch let APIError.clientError(status, _, _) where status == 404 {
            isUnsupported = true
            calls = []
        } catch {
            // A missed beat.
        }
    }

    private func take(_ answer: LivePresenceResponse, appState: AppState) {
        if let every = answer.everyMs { beat = min(60, max(3, Double(every) / 1000)) }
        let now = Date()
        let ringing = answer.calls.filter { !answered.contains($0.id) && $0.msLeft > 1_000 }
        var ends: [String: Date] = [:]
        for call in ringing {
            let serverEnd = now.addingTimeInterval(Double(call.msLeft) / 1000)
            // The fuse never grows back: a late answer must not relight it.
            ends[call.id] = min(until[call.id] ?? serverEnd, serverEnd)
        }
        if ends != until { until = ends }
        if ringing != calls { calls = ringing }
        for call in ringing where !announced.contains(call.id) {
            announced.insert(call.id)
            announce(call, appState: appState)
        }
    }

    /// A call has come: heard everywhere, and told on the ribbon away from the hub
    /// (on the hub the widget under the hero says it).
    private func announce(_ call: LiveCall, appState: AppState) {
        SFXManager.shared.play(.warDrums)
        HapticManager.heavy()
        guard !appState.mainPath.isEmpty else { return }
        appState.showToast(
            tr("\(call.from.characterName) Calls You to a Duel", "\(call.from.characterName) зовёт тебя на дуэль"),
            subtitle: call.isFriendly ? tr("Friendly duel, live. Nothing at stake.", "Дружеская дуэль, вживую. На кону ничего.") : tr("Challenge, live. Rating and gold at stake.", "Вызов, вживую. На кону рейтинг и золото."),
            type: .info,
            actionLabel: tr("Fight", "В бой")
        ) { [weak self] in
            self?.accept(call, appState: appState)
        }
    }

    // MARK: - Answers

    /// The fuse burnt out, or the player put the call off: it rings no more here.
    func drop(_ call: LiveCall) {
        answered.insert(call.id)
        calls.removeAll { $0.id == call.id }
        until[call.id] = nil
    }

    /// FIGHT: sit down at the table that waits, or open the challenge's duel with
    /// a chair kept for whoever sent it.
    func accept(_ call: LiveCall, appState: AppState) {
        guard let hero = appState.currentCharacter, fightsOpen == 0 else { return }
        guard !appState.interactiveCombatLocallyDisabled else {
            appState.showToast(tr("Duels are closed right now", "Дуэли сейчас закрыты"), subtitle: tr("Try again later", "Попробуй позже"), type: .info)
            return
        }
        if let end = until[call.id], end < Date() {
            drop(call)
            appState.showToast(tr("Too late", "Поздно"), subtitle: tr("\(call.from.characterName) did not wait", "\(call.from.characterName) уже не ждёт"), type: .info)
            return
        }
        drop(call)
        HapticManager.heavy()
        if call.type == "table", let matchId = call.matchId {
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: hero.id,
                opponentId: call.from.id,
                attackerMaxHp: hero.maxHp,
                // Placeholder until the table sends the real HP.
                defenderMaxHp: hero.maxHp,
                opponentType: .pvp,
                rival: call.from.hint,
                live: .join(matchId: matchId, isFriendly: call.isFriendly)
            ))
        } else if let challengeId = call.challengeId {
            // Taken up: the hub's own challenge banner must not offer it again.
            if let cache {
                cache.cacheIncomingChallenges(cache.incomingChallenges.filter { $0.id != challengeId })
            }
            // The same duel a challenge always opens (/pvp/match/start accepts it);
            // the server keeps a chair for the sender, who is still waiting.
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: hero.id,
                opponentId: call.from.id,
                attackerMaxHp: hero.maxHp,
                defenderMaxHp: hero.maxHp,
                opponentType: .pvp,
                challengeId: challengeId,
                rival: call.from.hint
            ))
        }
    }

    /// NOT NOW. A table that waits is told at once, so its owner fights the
    /// shadow without sitting out the fuse; a challenge stays a letter, to be
    /// answered or declined like any other.
    func putOff(_ call: LiveCall) {
        drop(call)
        HapticManager.light()
        guard call.type == "table", let matchId = call.matchId else { return }
        Task {
            _ = try? await APIClient.shared.post(
                APIEndpoints.pvpLiveDecline, body: LiveMatchRequest(matchId: matchId)) as LiveLeaveResponse
        }
    }

    #if DEBUG
    /// Pictures without a server (`DuelPreviewView`, scene `live`): this call rings
    /// with so much of its fuse left. Call it again to keep the fuse where it is.
    func previewRing(_ call: LiveCall?, left: Double = 18) {
        guard let call else {
            calls = []
            until = [:]
            return
        }
        if calls != [call] { calls = [call] }
        until = [call.id: Date().addingTimeInterval(left)]
    }
    #endif

    // MARK: - Calling somebody out

    /// A challenge was sent to somebody who is in the game right now: wait for
    /// the answer at the curtain. Accepted, the duel is fought live.
    static func waitForAnswer(appState: AppState, isDiceOn: Bool, challengeId: String, rivalId: String, rival: DuelRivalHint) {
        // Live duels are dice duels; and nobody is pulled out of a fight to wait.
        guard isDiceOn, !appState.interactiveCombatLocallyDisabled, shared.fightsOpen == 0,
              let hero = appState.currentCharacter else { return }
        HapticManager.medium()
        appState.mainPath.append(AppRoute.interactiveBattle(
            characterId: hero.id,
            opponentId: rivalId,
            attackerMaxHp: hero.maxHp,
            defenderMaxHp: hero.maxHp,
            opponentType: .pvp,
            rival: rival,
            live: .call(challengeId: challengeId)
        ))
    }
}

// MARK: - The root's clock

/// Says "I am here" while the game is on the screen and the hero is free.
struct LivePresenceClock: ViewModifier {
    let appState: AppState
    let cache: GameDataCache
    let isActive: Bool

    private struct Beat: Equatable {
        let heroId: String?
        let isActive: Bool
        let isFree: Bool
    }

    private var beat: Beat {
        Beat(heroId: appState.currentScreen == .game ? appState.currentCharacter?.id : nil,
             isActive: isActive,
             isFree: LiveDuelCenter.shared.fightsOpen == 0)
    }

    func body(content: Content) -> some View {
        content.task(id: beat) {
            let now = beat
            guard now.heroId != nil, now.isActive, now.isFree else { return }
            while !Task.isCancelled {
                await LiveDuelCenter.shared.tick(appState: appState, cache: cache)
                try? await Task.sleep(for: .seconds(LiveDuelCenter.shared.beat))
            }
        }
    }
}
