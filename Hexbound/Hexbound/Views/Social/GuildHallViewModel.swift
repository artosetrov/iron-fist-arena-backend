import Foundation
import SwiftUI

@MainActor @Observable
class GuildHallViewModel {
    enum Tab: String, CaseIterable {
        case allies = "ALLIES"
        case scrolls = "SCROLLS"
        case duels = "DUELS"
    }

    enum LoadState: Equatable {
        case idle, loading, loaded
        case error(String = tr("Something went wrong", "Что-то пошло не так"))
    }

    var selectedTab: Tab = .allies
    var loadState: LoadState = .idle

    // Allies tab
    var friends: [FriendEntry] = []
    var incomingRequests: [FriendRequest] = []
    var outgoingRequests: [FriendRequest] = []
    var friendCount: Int = 0
    var maxFriends: Int = 50

    // Scrolls tab
    var conversations: [Conversation] = []
    var scrollsLoadState: LoadState = .idle
    var activeThread: [DirectMessageItem] = []
    /// The fights the two had, oldest first: they stand between the letters by their time.
    var threadFights: [ThreadFight] = []
    var activeThreadCharacterId: String?
    var activeThreadCharacterName: String?
    var activeThreadCharacterAvatar: String?
    var activeThreadCharacterClass: String?
    var threadLoadState: LoadState = .idle
    var isSendingMessage = false
    var isLoadingThreadMessages = false
    var composedMessage = ""

    // Relationship stats (shown in thread header)
    var relationshipStats: RelationshipStats?

    // Duels tab
    var incomingChallenges: [IncomingChallenge] = []
    var outgoingChallenges: [OutgoingChallenge] = []
    var completedChallenges: [CompletedChallenge] = []
    var duelsLoadState: LoadState = .idle
    /// The "Enter a Duel Code" dialog (DuelLink.swift).
    var isEnteringDuelCode = false

    // Processing states
    var processingRequestId: String?
    var processingFriendId: String?
    var processingChallengeId: String?
    var sendMessageError: String?
    var actionError: String?

    // Thread polling
    private var isPollingActive = false
    /// IDs of optimistic messages not yet confirmed by server — polling preserves these
    private var pendingTempIds: Set<String> = []

    private let socialService = SocialService.shared
    private let challengeService = ChallengeService.shared
    private let messageService = MessageService.shared
    private var characterId: String
    private let appState: AppState
    /// Set by the guild hall screen: decides whether a challenge is fought on
    /// the dice board (`interactiveCombatEnabled`).
    var cache: GameDataCache?

    init(characterId: String, appState: AppState) {
        self.characterId = characterId
        self.appState = appState
    }

    // MARK: - Thread Polling (auto-refresh incoming messages)

    func startThreadPolling() {
        guard !isPollingActive else { return }
        isPollingActive = true
        Task { [weak self] in
            var consecutiveFailures = 0
            while let self, self.isPollingActive {
                try? await Task.sleep(for: .seconds(5))
                guard self.isPollingActive, let targetId = self.activeThreadCharacterId else { break }

                do {
                    let page = try await self.messageService.getThread(
                        characterId: self.characterId,
                        withCharacterId: targetId
                    )
                    let messages = page.messages
                    consecutiveFailures = 0
                    // Somebody else's thread was opened while this answer was on its way.
                    guard self.activeThreadCharacterId == targetId else { continue }
                    // A fight the two had meanwhile (a duel called from this very thread).
                    if let fights = page.fights, fights != self.threadFights {
                        self.threadFights = fights
                    }

                    // Snapshot pending temp IDs to avoid race with sendMessage()
                    let currentPendingIds = self.pendingTempIds
                    let tempMessages = self.activeThread.filter { currentPendingIds.contains($0.id) }

                    // Only update if server data actually changed
                    let confirmedCount = self.activeThread.count - tempMessages.count
                    let serverLastId = messages.last?.id
                    let localLastConfirmed = self.activeThread.last(where: { !currentPendingIds.contains($0.id) })?.id

                    if messages.count != confirmedCount || serverLastId != localLastConfirmed {
                        var merged = messages
                        merged.append(contentsOf: tempMessages)
                        self.activeThread = merged
                    }
                } catch {
                    consecutiveFailures += 1
                    #if DEBUG
                    print("[GuildHallVM] poll failure #\(consecutiveFailures): \(error)")
                    #endif
                    if consecutiveFailures >= 3 {
                        self.sendMessageError = tr("Lost connection to chat", "Связь с чатом пропала")
                        break
                    }
                }
            }
        }
    }

    func stopThreadPolling() {
        isPollingActive = false
    }

    // MARK: - Load Data

    func loadFriends() async {
        // Stale-while-revalidate: the skeleton only when there is nothing to
        // show. A refresh (re-appear, accept) keeps the list on screen
        // instead of swapping it for skeletons (latency pass 2026-10-15).
        if loadState != .loaded {
            loadState = .loading
        }
        do {
            let response = try await socialService.getFriends(characterId: characterId)
            friends = response.friends.sorted { f1, f2 in
                // Online first, then by name
                let s1 = f1.onlineStatus
                let s2 = f2.onlineStatus
                if s1 != s2 {
                    return onlineOrder(s1) < onlineOrder(s2)
                }
                return f1.characterName < f2.characterName
            }
            incomingRequests = response.incomingRequests
            outgoingRequests = response.outgoingRequests
            friendCount = response.count
            maxFriends = response.maxFriends
            loadState = .loaded
        } catch let apiError as APIError {
            switch apiError {
            case .serverError(_, let msg):
                loadState = .error(msg)
            case .networkError:
                loadState = .error(tr("No connection", "Нет связи"))
            default:
                loadState = .error(tr("Failed to load allies", "Союзники не загрузились"))
            }
            #if DEBUG
            print("[GuildHallVM] loadFriends error: \(apiError)")
            #endif
        } catch {
            loadState = .error(tr("Failed to load allies", "Союзники не загрузились"))
            #if DEBUG
            print("[GuildHallVM] loadFriends unexpected: \(error)")
            #endif
        }
    }

    private func onlineOrder(_ status: OnlineStatus) -> Int {
        switch status {
        case .online: return 0
        case .away: return 1
        case .offline: return 2
        }
    }

    // MARK: - Friend Actions (Optimistic UI)

    /// Result of an optimistic action — caller shows toast based on this
    enum ActionResult {
        case success
        case failed(String)
    }

    func acceptRequest(_ request: FriendRequest) -> ActionResult {
        // Optimistic: remove from requests, add to friends
        let savedRequests = incomingRequests
        let savedFriends = friends
        let savedCount = friendCount
        incomingRequests.removeAll { $0.friendshipId == request.friendshipId }
        let newFriend = FriendEntry(
            id: request.id,
            friendshipId: request.friendshipId,
            characterName: request.characterName,
            characterClass: request.characterClass,
            origin: request.origin,
            level: request.level,
            pvpRating: request.pvpRating,
            avatar: request.avatar,
            lastActiveAt: nil
        )
        friends.append(newFriend)
        friendCount = friends.count
        HapticManager.light()

        // Fire API in background
        Task { [weak self] in
            guard let self else { return }
            let success = await self.socialService.acceptFriendRequest(
                characterId: self.characterId,
                requesterId: request.id
            )
            if !success {
                self.incomingRequests = savedRequests
                self.friends = savedFriends
                self.friendCount = savedCount
                self.actionError = tr("Failed to accept request", "Запрос принять не удалось")
            } else {
                // Silently refresh to get accurate data
                await self.loadFriends()
            }
        }
        return .success
    }

    func declineRequest(_ request: FriendRequest) -> ActionResult {
        let savedRequests = incomingRequests
        incomingRequests.removeAll { $0.friendshipId == request.friendshipId }
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            let success = await self.socialService.declineFriendRequest(
                characterId: self.characterId,
                requesterId: request.id
            )
            if !success {
                self.incomingRequests = savedRequests
                self.actionError = tr("Failed to decline request", "Запрос отклонить не удалось")
            }
        }
        return .success
    }

    /// The server's `remove` takes away an unanswered request of one's own too.
    func takeBackRequest(_ request: FriendRequest) {
        let saved = outgoingRequests
        outgoingRequests.removeAll { $0.friendshipId == request.friendshipId }
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            let success = await self.socialService.removeFriend(characterId: self.characterId, friendId: request.id)
            if !success {
                self.outgoingRequests = saved
                self.actionError = tr("Failed to take the request back", "Запрос забрать не удалось")
            }
        }
    }

    func removeFriend(_ friend: FriendEntry) -> ActionResult {
        let savedFriends = friends
        let savedCount = friendCount
        friends.removeAll { $0.id == friend.id }
        friendCount = friends.count
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            let success = await self.socialService.removeFriend(
                characterId: self.characterId,
                friendId: friend.id
            )
            if !success {
                self.friends = savedFriends
                self.friendCount = savedCount
                self.actionError = tr("Failed to remove ally", "Союзника убрать не удалось")
            }
        }
        return .success
    }

    func blockUser(_ targetId: String) -> ActionResult {
        let savedFriends = friends
        let savedRequests = incomingRequests
        let savedCount = friendCount
        friends.removeAll { $0.id == targetId }
        incomingRequests.removeAll { $0.id == targetId }
        friendCount = friends.count
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            let success = await self.socialService.blockUser(
                characterId: self.characterId,
                targetId: targetId
            )
            if !success {
                self.friends = savedFriends
                self.incomingRequests = savedRequests
                self.friendCount = savedCount
                self.actionError = tr("Failed to block user", "Заблокировать не удалось")
            }
        }
        return .success
    }

    // MARK: - Computed

    var onlineFriends: [FriendEntry] {
        friends.filter { $0.onlineStatus == .online || $0.onlineStatus == .away }
    }

    var offlineFriends: [FriendEntry] {
        friends.filter { $0.onlineStatus == .offline }
    }

    var alliesBadgeCount: Int {
        incomingRequests.count
    }

    var duelsBadgeCount: Int {
        incomingChallenges.count
    }

    var scrollsBadgeCount: Int {
        conversations.reduce(0) { $0 + $1.unreadCount }
    }

    // MARK: - Scrolls (Messages)

    func loadConversations() async {
        // Cache-first: only show skeleton if no cached conversations
        if conversations.isEmpty {
            scrollsLoadState = .loading
        }
        do {
            let response = try await messageService.getConversations(characterId: characterId)
            conversations = response
            scrollsLoadState = .loaded
        } catch {
            if conversations.isEmpty {
                scrollsLoadState = .error(tr("Failed to load scrolls", "Свитки не загрузились"))
            }
        }
    }

    func openThread(characterId targetId: String, characterName: String, avatar: String? = nil, characterClass: String? = nil) async {
        activeThreadCharacterId = targetId
        activeThreadCharacterName = characterName
        activeThreadCharacterAvatar = avatar ?? conversations.first(where: { $0.otherCharacter.id == targetId })?.otherCharacter.avatar
        activeThreadCharacterClass = characterClass ?? conversations.first(where: { $0.otherCharacter.id == targetId })?.otherCharacter.characterClass
        // Show thread UI instantly — messages + relationship load in background
        threadLoadState = .loaded
        composedMessage = ""
        activeThread = []
        threadFights = []
        relationshipStats = nil
        isLoadingThreadMessages = true
        do {
            // Parallel: messages + relationship stats
            async let messagesTask = messageService.getThread(
                characterId: characterId,
                withCharacterId: targetId
            )
            async let relationshipTask = messageService.getRelationship(
                characterId: characterId,
                targetId: targetId
            )

            let page = try await messagesTask
            withAnimation(MotionConstants.snappy) {
                activeThread = page.messages
                threadFights = page.fights ?? []
            }
            isLoadingThreadMessages = false

            // Relationship stats — non-critical, don't fail thread on error
            if let stats = try? await relationshipTask {
                withAnimation(MotionConstants.snappy) {
                    relationshipStats = stats
                }
            }

            // Background: refresh conversations to update read status
            Task { [weak self] in
                await self?.loadConversations()
            }
        } catch {
            isLoadingThreadMessages = false
            if activeThread.isEmpty {
                threadLoadState = .error(tr("Failed to load messages", "Письма не загрузились"))
            }
        }
    }

    /// The server's own words for a letter it will not carry (a bot, a block, a daily limit).
    private static func refusal(_ error: Error) -> String? {
        guard let api = error as? APIError, let status = api.statusCode, (400..<500).contains(status) else { return nil }
        return api.errorDescription
    }

    func sendMessage() async {
        guard let targetId = activeThreadCharacterId else { return }
        let content = composedMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, content.count <= 200 else { return }

        // Optimistic: show message immediately — no waiting for server
        let tempId = "temp-\(UUID().uuidString)"
        let optimisticMsg = DirectMessageItem(
            id: tempId,
            senderId: characterId,
            content: content,
            isQuick: false,
            quickId: nil,
            isRead: false,
            createdAt: ISO8601DateFormatter().string(from: Date())
        )
        pendingTempIds.insert(tempId)
        withAnimation(.easeOut(duration: 0.25)) {
            activeThread.append(optimisticMsg)
        }
        composedMessage = ""
        isSendingMessage = true
        HapticManager.light()

        // Background: actual API call
        sendMessageError = nil
        do {
            let sent = try await messageService.sendMessage(
                characterId: characterId,
                targetId: targetId,
                content: content
            )
            // Replace temp message with real one (animated status change)
            pendingTempIds.remove(tempId)
            withAnimation(MotionConstants.snappy) {
                if let idx = activeThread.firstIndex(where: { $0.id == tempId }) {
                    activeThread[idx] = DirectMessageItem(
                        id: sent.id,
                        senderId: characterId,
                        content: sent.content,
                        isQuick: false,
                        quickId: nil,
                        isRead: false,
                        createdAt: sent.createdAt
                    )
                }
            }
        } catch {
            // Remove optimistic message on failure
            pendingTempIds.remove(tempId)
            withAnimation(MotionConstants.snappy) {
                activeThread.removeAll(where: { $0.id == tempId })
            }
            sendMessageError = Self.refusal(error) ?? tr("Failed to send message", "Сообщение не отправилось")
        }
        isSendingMessage = pendingTempIds.isEmpty ? false : true
    }

    func sendQuickMessage(_ quickId: String) async {
        guard let targetId = activeThreadCharacterId else { return }

        // Optimistic: show quick message immediately — no waiting for server
        let quick = QuickMessage(rawValue: quickId)
        let tempId = "temp-quick-\(UUID().uuidString)"
        let optimisticMsg = DirectMessageItem(
            id: tempId,
            senderId: characterId,
            content: quick?.displayText ?? quickId,
            isQuick: true,
            quickId: quickId,
            isRead: false,
            createdAt: ISO8601DateFormatter().string(from: Date())
        )
        pendingTempIds.insert(tempId)
        withAnimation(.easeOut(duration: 0.25)) {
            activeThread.append(optimisticMsg)
        }
        isSendingMessage = true
        HapticManager.light()

        // Background: actual API call
        do {
            let sent = try await messageService.sendQuickMessage(
                characterId: characterId,
                targetId: targetId,
                quickId: quickId
            )
            // Replace temp with real message (animated status change)
            pendingTempIds.remove(tempId)
            withAnimation(MotionConstants.snappy) {
                if let idx = activeThread.firstIndex(where: { $0.id == tempId }) {
                    activeThread[idx] = DirectMessageItem(
                        id: sent.id,
                        senderId: characterId,
                        content: sent.content,
                        isQuick: true,
                        quickId: quickId,
                        isRead: false,
                        createdAt: sent.createdAt
                    )
                }
            }
        } catch {
            // Remove optimistic on failure
            pendingTempIds.remove(tempId)
            withAnimation(MotionConstants.snappy) {
                activeThread.removeAll(where: { $0.id == tempId })
            }
            sendMessageError = Self.refusal(error) ?? tr("Failed to send message", "Сообщение не отправилось")
        }
        isSendingMessage = pendingTempIds.isEmpty ? false : true
    }

    func closeThread() {
        stopThreadPolling()
        activeThreadCharacterId = nil
        activeThreadCharacterName = nil
        activeThreadCharacterAvatar = nil
        activeThreadCharacterClass = nil
        activeThread = []
        threadFights = []
        threadLoadState = .idle
        pendingTempIds.removeAll()
        isSendingMessage = false
        relationshipStats = nil
    }

    // MARK: - Duels

    func loadChallenges() async {
        if duelsLoadState != .loaded {
            duelsLoadState = .loading
        }
        do {
            let response = try await challengeService.getChallenges(characterId: characterId)
            incomingChallenges = response.incoming
            outgoingChallenges = response.outgoing
            completedChallenges = response.completed
            duelsLoadState = .loaded
        } catch {
            duelsLoadState = .error(tr("Failed to load duels", "Дуэли не загрузились"))
        }
    }

    /// Accepts an incoming challenge, builds CombatData, and navigates to combat playback screen.
    /// Returns error message on failure (nil on success) so the View can show a toast.
    func acceptChallenge(_ challenge: IncomingChallenge) async -> String? {
        guard processingChallengeId == nil else { return nil } // prevent double-tap
        // Client-side expiry check — don't waste API call on expired challenges
        if challenge.isExpired {
            incomingChallenges.removeAll { $0.id == challenge.id }
            return tr("This challenge has expired", "Этот вызов истёк")
        }
        // Client-side stamina pre-check — mirrors ArenaViewModel; server is
        // still authoritative, but this avoids the spinner → error round-trip.
        let staminaCost = AppConstants.pvpStaminaCost
        if (appState.currentCharacter?.currentStamina ?? 0) < staminaCost {
            // Toast with a Refill action instead of a dead-end error string.
            CharacterService.showOutOfStamina(appState: appState)
            return nil
        }
        // Dice duel (2026-12-20): an accepted challenge is fought on the dice
        // board. /pvp/match/start accepts it when the duel opens and
        // /pvp/match/complete closes it; the one-request auto-fight below is
        // the fallback when dice combat is off.
        if let cache, cache.interactiveCombatEnabled, !appState.interactiveCombatLocallyDisabled,
           let char = appState.currentCharacter {
            incomingChallenges.removeAll { $0.id == challenge.id }
            cache.invalidateIncomingChallenges()
            HapticManager.heavy()
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: char.id,
                opponentId: challenge.challenger.id,
                attackerMaxHp: char.maxHp,
                // Placeholder until /match/start sends the challenger's real HP.
                defenderMaxHp: char.maxHp,
                opponentType: .pvp,
                challengeId: challenge.id,
                rival: DuelRivalHint(name: challenge.challenger.characterName, level: challenge.challenger.level,
                                     characterClass: challenge.challenger.classEnum, avatar: challenge.challenger.avatar)
            ))
            return nil
        }

        processingChallengeId = challenge.id
        defer { processingChallengeId = nil }

        // Latency pass (2026-10-15): the duel is resolved server-side in this
        // one request, and CombatDetailView already has a "preparing" state
        // for nil data — so the combat screen is pushed on the tap and the
        // result is injected when it lands (it used to wait the round trip).
        appState.combatData = nil
        appState.combatResult = nil
        appState.resolveResult = nil
        appState.pendingLoot = []
        appState.mainPath.append(AppRoute.combat)
        let combatDepth = appState.mainPath.count
        HapticManager.heavy()
        func popCombatIfStillShowing() {
            if appState.mainPath.count == combatDepth, combatDepth > 0 {
                appState.mainPath.removeLast()
            }
        }

        do {
            let result = try await challengeService.acceptChallenge(
                characterId: characterId,
                challengeId: challenge.id
            )

            // Build CombatData from duel result for combat playback
            // Defender = current player (accepter), Challenger = opponent
            let playerFighter = CombatFighter(
                id: result.defender.id,
                characterName: result.defender.characterName,
                characterClass: CharacterClass(rawValue: result.defender.characterClass) ?? .warrior,
                origin: CharacterOrigin(rawValue: result.defender.origin ?? "human") ?? .human,
                level: result.defender.level,
                maxHp: result.defender.maxHp,
                currentHp: nil,
                avatar: result.defender.avatar
            )
            let enemyFighter = CombatFighter(
                id: result.challenger.id,
                characterName: result.challenger.characterName,
                characterClass: CharacterClass(rawValue: result.challenger.characterClass) ?? .warrior,
                origin: CharacterOrigin(rawValue: result.challenger.origin ?? "human") ?? .human,
                level: result.challenger.level,
                maxHp: result.challenger.maxHp,
                currentHp: nil,
                avatar: result.challenger.avatar
            )

            let combatResultInfo = CombatResultInfo(
                isWin: result.won,
                winnerId: result.winnerId,
                goldReward: result.goldReward,
                xpReward: result.xpReward,
                turnsTaken: result.totalTurns,
                ratingChange: result.ratingChange,
                ratingBefore: nil,
                ratingAfter: nil,
                tierChange: nil,
                firstWinBonus: nil,
                leveledUp: nil,
                newLevel: nil,
                statPointsAwarded: nil,
                passivePointsAwarded: nil
            )

            let combatData = CombatData(
                player: playerFighter,
                enemy: enemyFighter,
                combatLog: result.combatLog,
                result: combatResultInfo,
                rewards: CombatRewards(gold: result.goldReward, xp: result.xpReward),
                source: "challenge",
                matchId: result.matchId
            )

            // Remove accepted challenge from list
            incomingChallenges.removeAll { $0.id == challenge.id }

            // Deliver combat data to the already-visible combat screen —
            // CombatDetailView picks this up and starts playback
            appState.combatData = combatData

            // Pre-fill resolve result so CombatResultDetailView has reward data
            // (challenge combat is already resolved server-side, no need for separate resolve call)
            appState.resolveResult = ResolveResult(
                verified: true,
                clientMatches: true,
                serverWinnerId: result.winnerId,
                goldReward: result.goldReward,
                xpReward: result.xpReward,
                ratingChange: result.ratingChange,
                // Guild challenge endpoint doesn't expose absolute rating bounds yet —
                // RewardsBlock falls back to delta-only on nil.
                ratingBefore: nil,
                ratingAfter: nil,
                tierChange: nil,
                firstWinBonus: false,
                leveledUp: false,
                newLevel: nil,
                statPointsAwarded: nil,
                passivePointsAwarded: nil,
                loot: [],
                staminaCurrent: appState.currentCharacter?.currentStamina ?? 0,
                staminaMax: appState.currentCharacter?.maxStamina ?? 180,
                matchId: result.matchId,
                durabilityDegraded: [],
                hpCurrent: nil,
                hpMax: nil
            )

            return nil
        } catch let apiError as APIError {
            popCombatIfStillShowing()
            HapticManager.error()
            switch apiError {
            case .serverError(_, let msg):
                return msg
            default:
                return apiError.localizedDescription
            }
        } catch {
            popCombatIfStillShowing()
            HapticManager.error()
            return tr("Failed to start duel", "Дуэль не началась")
        }
    }

    func declineChallenge(_ challenge: IncomingChallenge) -> ActionResult {
        let savedChallenges = incomingChallenges
        incomingChallenges.removeAll { $0.id == challenge.id }
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.challengeService.declineChallenge(
                    characterId: self.characterId,
                    challengeId: challenge.id
                )
            } catch {
                self.incomingChallenges = savedChallenges
                self.actionError = tr("Failed to decline challenge", "Вызов отклонить не удалось")
            }
        }
        return .success
    }

    func cancelOutgoingChallenge(_ challenge: OutgoingChallenge) -> ActionResult {
        guard processingChallengeId == nil else { return .success } // prevent double-tap
        processingChallengeId = challenge.id
        let savedChallenges = outgoingChallenges
        outgoingChallenges.removeAll { $0.id == challenge.id }
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            defer { self.processingChallengeId = nil }
            do {
                try await self.challengeService.cancelChallenge(
                    characterId: self.characterId,
                    challengeId: challenge.id
                )
            } catch {
                self.outgoingChallenges = savedChallenges
                self.actionError = tr("Failed to cancel challenge", "Вызов отменить не удалось")
            }
        }
        return .success
    }

    private var sendingChallengeTargetId: String?

    /// `rival`: who is called, for the wait at the curtain when they are in the
    /// game right now (a live duel); without it the challenge is only sent.
    func sendChallenge(targetId: String, message: String? = nil, rival: DuelRivalHint? = nil) -> ActionResult {
        guard sendingChallengeTargetId == nil else { return .success } // prevent double-tap
        sendingChallengeTargetId = targetId
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            defer { self.sendingChallengeTargetId = nil }
            do {
                let sent = try await self.challengeService.sendChallenge(
                    characterId: self.characterId,
                    targetId: targetId,
                    message: message
                )
                self.waitIfOnline(sent, rivalId: targetId, rival: rival)
            } catch {
                self.actionError = tr("Failed to send challenge", "Вызов не отправился")
            }
        }
        return .success
    }

    /// The one called is in the game right now: wait for the answer at the
    /// curtain. Taken up, the duel is fought live (`LiveDuelCenter`).
    private func waitIfOnline(_ sent: SentChallengeInfo, rivalId: String, rival: DuelRivalHint?) {
        guard sent.defenderOnline == true, let rival else { return }
        LiveDuelCenter.waitForAnswer(
            appState: appState,
            isDiceOn: cache?.interactiveCombatEnabled ?? true,
            challengeId: sent.id,
            rivalId: rivalId,
            rival: rival
        )
    }

    /// Count of pending outgoing challenges (for daily limit display)
    var pendingOutgoingCount: Int {
        outgoingChallenges.filter { $0.status == "pending" }.count
    }

    // MARK: - Warriors You've Met (empty Allies / Duels)

    /// Real players from recent Arena fights, newest first — the next step on
    /// an empty Allies or Duels tab. The arena's own fighters are left out: nobody
    /// would answer, and every request in the game had gone to one (QA 2026-12-28).
    var metWarriors: [MetWarrior] = []
    /// False until the first history read — the empty tabs show skeletons
    /// meanwhile instead of jumping from the full scene to the list.
    var metWarriorsLoaded = false
    /// Ally requests sent from the empty Allies tab (button shows SENT).
    var allyRequestSentIds: Set<String> = []
    /// Challenges sent from the empty Duels tab (button shows SENT).
    var challengeSentIds: Set<String> = []

    /// Warriors you can still ask to be allies: not an ally yet, no request
    /// either way.
    var allySuggestions: [MetWarrior] {
        let taken = Set(friends.map(\.id))
            .union(incomingRequests.map(\.id))
            .union(outgoingRequests.map(\.id))
        return Array(metWarriors.filter { !taken.contains($0.id) }.prefix(3))
    }

    var duelSuggestions: [MetWarrior] {
        Array(metWarriors.prefix(2))
    }

    /// Cache-first: Arena already keeps the match history warm.
    func loadMetWarriors(cache: GameDataCache) async {
        defer { metWarriorsLoaded = true }
        let stale = cache.staleHistory()
        if let stale {
            metWarriors = Self.buildMetWarriors(from: stale, excluding: characterId)
            metWarriorsLoaded = true
        }
        guard cache.cachedHistory() == nil else { return }
        let fresh = await PvPService(appState: appState).getHistory()
        // getHistory() returns [] on any failure, and history never shrinks —
        // don't let a failed fetch wipe known warriors (or Arena's HISTORY).
        if fresh.isEmpty, let stale, !stale.isEmpty { return }
        cache.cacheHistory(fresh)
        metWarriors = Self.buildMetWarriors(from: fresh, excluding: characterId)
    }

    private static func buildMetWarriors(from history: [MatchHistory], excluding selfId: String) -> [MetWarrior] {
        var seen = Set<String>()
        return history.compactMap { match in
            let opponent = match.opponent
            guard match.hasLivingOpponent, opponent.id != selfId, seen.insert(opponent.id).inserted else { return nil }
            let ago = match.timeAgo
            let outcome = match.won ? tr("you won", "победа твоя") : tr("beat you", "победил тебя")
            return MetWarrior(
                id: opponent.id,
                name: opponent.name,
                characterClass: opponent.characterClass,
                level: opponent.level,
                avatar: opponent.avatar,
                lastFight: ago.isEmpty ? outcome : "\(outcome) \(ago)"
            )
        }
    }

    func sendAllyRequest(to warrior: MetWarrior) {
        guard !allyRequestSentIds.contains(warrior.id) else { return } // double-tap guard
        allyRequestSentIds.insert(warrior.id)
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            if let error = await self.socialService.sendFriendRequest(
                characterId: self.characterId,
                targetId: warrior.id
            ) {
                self.allyRequestSentIds.remove(warrior.id)
                self.actionError = error
            } else {
                self.appState.showToast(tr("Ally Request Sent", "Запрос в союзники отправлен"), subtitle: warrior.name, type: .info)
                // Moves the warrior into the "sent" list above the suggestions,
                // which filters them out — so the SENT mark can go. Keeping it
                // would bring them back disabled after a decline.
                await self.loadFriends()
                self.allyRequestSentIds.remove(warrior.id)
            }
        }
    }

    /// DUEL from a conversation's header (2026-12-19): the same flow as
    /// `challenge(_:)` — stamina pre-check, send, toast, reload.
    func challengeThreadPartner() {
        guard let id = activeThreadCharacterId, let name = activeThreadCharacterName else { return }
        challenge(MetWarrior(
            id: id,
            name: name,
            characterClass: CharacterClass(rawValue: activeThreadCharacterClass ?? "") ?? .warrior,
            level: 0,
            avatar: activeThreadCharacterAvatar,
            lastFight: ""
        ))
    }

    /// A duel to the conversation partner is waiting for their answer.
    var threadPartnerChallengeSent: Bool {
        guard let id = activeThreadCharacterId else { return false }
        return challengeSentIds.contains(id)
            || outgoingChallenges.contains { $0.defender.id == id && $0.status == "pending" }
    }

    func challenge(_ warrior: MetWarrior) {
        guard !challengeSentIds.contains(warrior.id) else { return } // double-tap guard
        // Sending costs PvP stamina server-side (api/social/challenges).
        // Same pre-check as acceptChallenge: a Refill toast, not an error.
        let staminaCost = AppConstants.pvpStaminaCost
        if (appState.currentCharacter?.currentStamina ?? 0) < staminaCost {
            CharacterService.showOutOfStamina(appState: appState)
            return
        }
        challengeSentIds.insert(warrior.id)
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            do {
                let sent = try await self.challengeService.sendChallenge(
                    characterId: self.characterId,
                    targetId: warrior.id,
                    message: nil
                )
                if let stamina = self.appState.currentCharacter?.currentStamina {
                    self.appState.currentCharacter?.currentStamina = max(0, stamina - staminaCost)
                }
                self.waitIfOnline(sent, rivalId: warrior.id, rival: DuelRivalHint(
                    name: warrior.name, level: max(1, warrior.level),
                    characterClass: warrior.characterClass, avatar: warrior.avatar))
                self.appState.showToast(
                    tr("Challenge Sent", "Вызов отправлен"),
                    subtitle: tr("\(warrior.name) has 24h to respond", "У \(warrior.name) есть 24 ч на ответ"),
                    type: .info
                )
                // The tab turns into the SENT CHALLENGES list; drop the SENT
                // mark so a cancelled/expired challenge doesn't leave it stuck.
                await self.loadChallenges()
                self.challengeSentIds.remove(warrior.id)
            } catch {
                self.challengeSentIds.remove(warrior.id)
                // Server copy is player-facing: daily limit, no stamina, busy target.
                switch error as? APIError {
                case .serverError(_, let message)?, .clientError(_, let message, _)?, .rateLimited(let message)?:
                    self.actionError = message
                default:
                    self.actionError = tr("Failed to send challenge", "Вызов не отправился")
                }
            }
        }
    }
}

/// A real player from your recent Arena fights.
struct MetWarrior: Identifiable, Equatable {
    let id: String
    let name: String
    let characterClass: CharacterClass
    let level: Int
    let avatar: String?
    /// "beat you 2h ago" / "you won 1d ago"
    let lastFight: String
}
