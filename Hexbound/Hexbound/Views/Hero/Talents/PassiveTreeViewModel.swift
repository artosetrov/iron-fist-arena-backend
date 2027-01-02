//
//  PassiveTreeViewModel.swift
//  Hexbound
//
//  Drives the Talents tab: loads the tree catalog + the hero's unlocks, stages
//  LEARN taps (nothing is spent until APPLY), stages a whole path to a locked
//  node, commits the staged set, respecs.
//
//  2026-12-18 (talent tree redesign): the active-skill loadout, the potion
//  loadout and the 4th-slot gem purchase are gone from this tab — dice fights
//  never read active slots or consumables (`pvp/match/start`), so they were a
//  dead screen and a dead purchase. Server endpoints are untouched.
//

import SwiftUI

/// Sheets over the tree that aren't a node card.
enum TalentSheet: Equatable {
    case build, help
}

/// The "TALENTS FORGED" moment after APPLY: what changed, and which nodes flash.
struct TalentForgedMoment: Equatable, Identifiable {
    let id = UUID()
    let summary: String
    let nodeIds: Set<String>
}

/// Cheapest way to a locked node: the nodes still to learn, in order, and their rank-1 SP.
struct TalentPath: Equatable {
    let steps: [PassiveNode]
    let total: Int
}

@MainActor
@Observable
final class PassiveTreeViewModel {
    // Dependencies
    private let service: PassiveTreeService
    private let appState: AppState
    let characterId: String

    // Raw state
    var nodes: [PassiveNode] = []
    var connections: [PassiveConnection] = []
    var unlockedNodes: [CharacterPassiveUnlocked] = []
    var passivePointsAvailable: Int = 0

    // Respec — Talents v2 gives one free respec a week (`lastFreeRespecAt`).
    // nil = the backend didn't say (older build): the server still uses the free one first.
    var freeRespecAvailable: Bool?
    var nextFreeRespecAt: Date?
    var respecGemCost: Int = 50

    // UI state
    var isLoading: Bool = false
    var isMutating: Bool = false
    var selectedNode: PassiveNode? {
        didSet { if selectedNode?.id != oldValue?.id { clearRefusal() } }
    }
    var sheet: TalentSheet?
    var showRespecConfirm: Bool = false
    var errorMessage: String?
    var forged: TalentForgedMoment?

    // Pending allocation: key = node id, value = target rank (1 = first unlock,
    // 2/3 = rank-up). Staged nodes are drawn lit but not spent until commitPending().
    private(set) var pendingRanks: [String: Int] = [:]
    var pendingUnlockIds: Set<String> { Set(pendingRanks.keys) }

    // Derived — recomputed when inputs change
    private(set) var unlockedIds: Set<String> = []
    private(set) var unlockableIds: Set<String> = []
    private(set) var adjacency: [String: Set<String>] = [:]
    @ObservationIgnored private var byId: [String: PassiveNode] = [:]
    @ObservationIgnored private var orderIndex: [String: Int] = [:]

    init(service: PassiveTreeService, appState: AppState, characterId: String) {
        self.service = service
        self.appState = appState
        self.characterId = characterId
    }

    func node(_ id: String) -> PassiveNode? { byId[id] }

    /// Hero level — one skill point comes with every level.
    var level: Int { appState.currentCharacter?.level ?? 1 }

    // MARK: - Rank helpers

    /// Committed rank from the server (1…maxRank), 0 when never unlocked.
    func committedRank(for nodeId: String) -> Int {
        unlockedNodes.first(where: { $0.nodeId == nodeId })?.currentRankResolved ?? 0
    }

    /// Rank including staging — what the node looks like in this session.
    func effectiveRank(for nodeId: String) -> Int {
        max(committedRank(for: nodeId), pendingRanks[nodeId] ?? 0)
    }

    /// SP to take this node from its committed rank to `targetRank`.
    func additionalSPCost(node: PassiveNode, toRank targetRank: Int) -> Int {
        let committed = committedRank(for: node.id)
        guard targetRank > committed else { return 0 }
        let schedule = node.rankCostSchedule
        var total = 0
        for i in committed..<min(targetRank, schedule.count) { total += schedule[i] }
        return total
    }

    /// SP for the next rank from the effective rank; nil at max.
    func nextRankCost(for node: PassiveNode) -> Int? {
        node.nextRankCost(currentRank: effectiveRank(for: node.id))
    }

    /// SP sunk into the tree (committed ranks).
    var spentPoints: Int {
        unlockedNodes.reduce(0) { sum, u in
            guard let n = byId[u.nodeId] else { return sum }
            let schedule = n.rankCostSchedule
            let paid = max(0, min(u.currentRankResolved, schedule.count))
            return sum + schedule.prefix(paid).reduce(0, +)
        }
    }

    // MARK: - Pending

    var pendingCost: Int {
        var total = 0
        for (id, target) in pendingRanks {
            guard let n = byId[id] else { continue }
            total += additionalSPCost(node: n, toRank: target)
        }
        return total
    }

    var pointsAvailableAfterPending: Int { passivePointsAvailable - pendingCost }
    var hasPendingChanges: Bool { !pendingRanks.isEmpty }

    /// "+10% Max HP · +2 Magic resist · Rune: Frenzy" for the staged set.
    var pendingSummary: String { summary(for: pendingRanks) }

    // MARK: - Load

    func load() async {
        if nodes.isEmpty { isLoading = true }
        async let tree = service.loadTree()
        async let character = service.loadCharacterPassives(characterId: characterId)
        let (t, c) = await (tree, character)

        if let t {
            // /api/passives/tree returns every class's nodes — keep this hero's
            // class plus shared nodes with no restriction.
            let myClass = appState.currentCharacter?.characterClass.rawValue
            let filteredNodes = t.nodes.filter { node in
                guard let restriction = node.classRestriction else { return true }
                return restriction == myClass
            }
            let allowedIds = Set(filteredNodes.map(\.id))
            connections = t.connections.filter {
                allowedIds.contains($0.fromId) && allowedIds.contains($0.toId)
            }
            byId = Dictionary(filteredNodes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            orderIndex = Dictionary(filteredNodes.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
            nodes = filteredNodes
            rebuildAdjacency()
        }
        if let c {
            unlockedNodes = c.unlockedNodes
            passivePointsAvailable = c.passivePointsAvailable
            appState.currentCharacter?.passivePointsAvailable = passivePointsAvailable
            if let free = c.freeRespecAvailable { freeRespecAvailable = free }
            nextFreeRespecAt = Self.parseDate(c.nextFreeRespecAt)
            if let cost = c.respecGemCost { respecGemCost = cost }
        } else if nodes.isEmpty {
            errorMessage = tr("Couldn't load your talents", "Таланты не загрузились")
        }
        recomputeDerived()
        isLoading = false
    }

    // MARK: - Derived state

    private func rebuildAdjacency() {
        var map: [String: Set<String>] = [:]
        for conn in connections {
            map[conn.fromId, default: []].insert(conn.toId)
            map[conn.toId, default: []].insert(conn.fromId)
        }
        adjacency = map
    }

    private func recomputeDerived() {
        clearRefusal()
        unlockedIds = Set(unlockedNodes.map(\.nodeId))
        let effectiveUnlocked = unlockedIds.union(pendingUnlockIds)
        var available: Set<String> = []
        for node in nodes where !effectiveUnlocked.contains(node.id) {
            if node.isStartNode {
                available.insert(node.id)
                continue
            }
            if let neighbors = adjacency[node.id], !neighbors.isDisjoint(with: effectiveUnlocked) {
                available.insert(node.id)
            }
        }
        unlockableIds = available
    }

    func isUnlocked(_ node: PassiveNode) -> Bool { unlockedIds.contains(node.id) }
    func isPending(_ node: PassiveNode) -> Bool { pendingRanks[node.id] != nil }

    /// Reachable now: learned (or staged) already, a start node, or next to one that is.
    func isReachable(_ node: PassiveNode) -> Bool {
        effectiveRank(for: node.id) > 0 || unlockableIds.contains(node.id)
    }

    /// Can the next rank of this node be staged right now?
    func canStageRankUp(_ node: PassiveNode) -> Bool {
        let eff = effectiveRank(for: node.id)
        guard eff < node.maxRankResolved else { return false }
        if eff == 0 && !unlockableIds.contains(node.id) { return false }
        guard let cost = node.nextRankCost(currentRank: eff) else { return false }
        return pointsAvailableAfterPending >= cost
    }

    // MARK: - Refusal (short of points)

    /// The hero pressed a node he can't pay for: the card and the points strip
    /// say why for as long as this stands.
    struct PointsRefusal: Equatable {
        let id: Int
        let nodeId: String
        let missing: Int
    }

    private(set) var pointsRefusal: PointsRefusal?
    @ObservationIgnored private var refusalCount = 0
    @ObservationIgnored private var refusalTask: Task<Void, Never>?

    /// The level that brings `missing` more points (one comes with each);
    /// nil when it lies past the last level.
    func levelBringing(_ missing: Int) -> Int? {
        let target = level + missing
        return target <= Character.maxLevel ? target : nil
    }

    func refusePoints(for node: PassiveNode, cost: Int) {
        let have = pointsAvailableAfterPending
        refusalCount += 1
        let raised = PointsRefusal(id: refusalCount, nodeId: node.id, missing: max(1, cost - have))
        pointsRefusal = raised
        SFXManager.shared.play(.uiError)
        HapticManager.error()
        AccessibilityNotification.Announcement("Not enough skill points. It costs \(cost), you have \(have).").post()
        refusalTask?.cancel()
        refusalTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(MotionConstants.walletRefusalLife))
            guard let self, !Task.isCancelled, self.pointsRefusal?.id == raised.id else { return }
            self.pointsRefusal = nil
        }
    }

    private func clearRefusal() {
        refusalTask?.cancel()
        if pointsRefusal != nil { pointsRefusal = nil }
    }

    // MARK: - Staging (LEARN stages, APPLY commits)

    /// Advance the staged target rank by one (locked → 1, or committed + 1 …).
    func stageNextRank(_ node: PassiveNode) {
        guard canStageRankUp(node) else { return }
        pendingRanks[node.id] = effectiveRank(for: node.id) + 1
        recomputeDerived()
        HapticManager.light()
    }

    /// Step a node's staged rank down by one; drops staged nodes that lose
    /// their link to anything learned.
    func unstageRankStep(_ node: PassiveNode) {
        guard let target = pendingRanks[node.id] else { return }
        let committed = committedRank(for: node.id)
        if target - 1 <= committed {
            pendingRanks.removeValue(forKey: node.id)
        } else {
            pendingRanks[node.id] = target - 1
        }
        cascadeRemoveOrphanedPending()
        recomputeDerived()
        HapticManager.light()
    }

    /// Drop the whole staged set.
    func resetPending() {
        guard !pendingRanks.isEmpty else { return }
        pendingRanks.removeAll()
        recomputeDerived()
        HapticManager.light()
    }

    /// After a removal, drop staged first-unlocks no longer linked to the
    /// committed ∪ still-staged frontier.
    private func cascadeRemoveOrphanedPending() {
        var changed = true
        while changed {
            changed = false
            recomputeDerived()
            for id in pendingRanks.keys {
                // Only first unlocks can lose their link; rank-ups sit on a learned node.
                guard committedRank(for: id) == 0 else { continue }
                guard let n = byId[id] else {
                    pendingRanks.removeValue(forKey: id); changed = true; break
                }
                let effective = unlockedIds.union(pendingRanks.keys).subtracting([id])
                let reachable = n.isStartNode || (adjacency[id] ?? []).contains(where: { effective.contains($0) })
                if !reachable {
                    pendingRanks.removeValue(forKey: id); changed = true; break
                }
            }
        }
    }

    // MARK: - Paths to locked nodes

    /// Cheapest path (rank-1 SP) from what is learned or staged to `target`.
    /// nil when the node is already reachable or learned.
    func pathTo(_ target: PassiveNode) -> TalentPath? {
        guard effectiveRank(for: target.id) == 0, !unlockableIds.contains(target.id) else { return nil }
        var dist: [String: Int] = [:]
        var prev: [String: String] = [:]
        var done = Set<String>()
        for n in nodes {
            if effectiveRank(for: n.id) > 0 { dist[n.id] = 0 }
            else if n.isStartNode { dist[n.id] = n.rankCostSchedule.first ?? n.cost }
        }
        while true {
            var best: (id: String, d: Int)?
            for n in nodes {
                guard let d = dist[n.id], !done.contains(n.id) else { continue }
                if let b = best {
                    if d < b.d { best = (n.id, d) }
                } else {
                    best = (n.id, d)
                }
            }
            guard let u = best else { break }
            if u.id == target.id { break }
            done.insert(u.id)
            let neighbors = (adjacency[u.id] ?? []).sorted { (orderIndex[$0] ?? 0) < (orderIndex[$1] ?? 0) }
            for v in neighbors {
                guard let vn = byId[v] else { continue }
                let w = effectiveRank(for: v) > 0 ? 0 : (vn.rankCostSchedule.first ?? vn.cost)
                let nd = u.d + w
                if dist[v].map({ nd < $0 }) ?? true {
                    dist[v] = nd
                    prev[v] = u.id
                }
            }
        }
        guard let total = dist[target.id] else { return nil }
        var steps: [PassiveNode] = []
        var cursor: String? = target.id
        var guardCount = 0
        while let c = cursor, guardCount < 64 {
            if effectiveRank(for: c) == 0, let n = byId[c] { steps.insert(n, at: 0) }
            cursor = prev[c]
            guardCount += 1
        }
        return TalentPath(steps: steps, total: total)
    }

    /// How much of a path the hero can stage now: (steps, SP).
    func affordablePrefix(of path: TalentPath) -> (steps: Int, sp: Int) {
        var left = pointsAvailableAfterPending
        var count = 0
        var sp = 0
        for step in path.steps {
            let cost = step.rankCostSchedule.first ?? step.cost
            guard cost <= left else { break }
            left -= cost
            sp += cost
            count += 1
        }
        return (count, sp)
    }

    /// Stage the path's first `maxSteps` nodes (all of them when nil), in order.
    func stagePath(to target: PassiveNode, maxSteps: Int? = nil) {
        guard let path = pathTo(target) else { return }
        var staged = 0
        for step in path.steps {
            if let m = maxSteps, staged >= m { break }
            guard canStageRankUp(step) else { break }
            pendingRanks[step.id] = 1
            recomputeDerived()
            staged += 1
        }
        if staged > 0 { HapticManager.light() }
    }

    // MARK: - Commit

    /// Commit every staged rank. First-unlocks go out BFS-style from the
    /// committed frontier, then rank-ups one step per call, so every call the
    /// server sees is valid. Optimistic per step; stops at the first failure
    /// and leaves the rest staged.
    func commitPending() {
        guard hasPendingChanges, !isMutating else { return }
        isMutating = true

        let prevPoints = passivePointsAvailable
        let prevUnlockedNodes = unlockedNodes
        let summaryLine = pendingSummary
        let flashIds = pendingUnlockIds
        let plan = commitPlan()
        HapticManager.light()

        Task { [weak self] in
            guard let self else { return }
            var anySuccess = false

            for step in plan {
                let result = await service.unlock(
                    characterId: characterId,
                    nodeId: step.node.id,
                    rank: step.targetRank
                )
                guard let result, result.success else { break }

                passivePointsAvailable = result.passivePointsAvailable
                appState.currentCharacter?.passivePointsAvailable = passivePointsAvailable
                if let stats = result.stats { applyStats(stats) }

                if step.targetRank == 1 {
                    unlockedNodes.append(CharacterPassiveUnlocked(
                        id: "optimistic-\(step.node.id)",
                        nodeId: step.node.id,
                        nodeKey: step.node.nodeKey,
                        name: step.node.name,
                        description: step.node.description,
                        bonusType: step.node.bonusType,
                        bonusStat: step.node.bonusStat,
                        bonusValue: step.node.bonusValue,
                        tier: step.node.tier,
                        cost: step.node.cost,
                        icon: step.node.icon,
                        isActivatable: step.node.isActivatable,
                        activeActionType: step.node.activeActionType,
                        activeCooldown: step.node.activeCooldown,
                        activeMagnitude: step.node.activeMagnitude,
                        unlockedAt: nil,
                        currentRank: result.currentRank ?? 1,
                        maxRank: result.maxRank ?? step.node.maxRankResolved
                    ))
                } else if let idx = unlockedNodes.firstIndex(where: { $0.nodeId == step.node.id }) {
                    let prev = unlockedNodes[idx]
                    unlockedNodes[idx] = CharacterPassiveUnlocked(
                        id: prev.id,
                        nodeId: prev.nodeId,
                        nodeKey: prev.nodeKey,
                        name: prev.name,
                        description: prev.description,
                        bonusType: prev.bonusType,
                        bonusStat: prev.bonusStat,
                        bonusValue: prev.bonusValue,
                        tier: prev.tier,
                        cost: prev.cost,
                        icon: prev.icon,
                        isActivatable: prev.isActivatable,
                        activeActionType: prev.activeActionType,
                        activeCooldown: prev.activeCooldown,
                        activeMagnitude: prev.activeMagnitude,
                        unlockedAt: prev.unlockedAt,
                        currentRank: result.currentRank ?? step.targetRank,
                        maxRank: result.maxRank ?? prev.maxRankResolved
                    )
                }

                if let target = pendingRanks[step.node.id], target <= step.targetRank {
                    pendingRanks.removeValue(forKey: step.node.id)
                }
                recomputeDerived()
                anySuccess = true
            }

            isMutating = false
            if anySuccess {
                SFXManager.shared.play(.uiConfirm)
                HapticManager.success()
                forged = TalentForgedMoment(summary: summaryLine, nodeIds: flashIds)
            } else {
                passivePointsAvailable = prevPoints
                unlockedNodes = prevUnlockedNodes
                appState.currentCharacter?.passivePointsAvailable = prevPoints
                recomputeDerived()
                appState.showToast(
                    tr("Failed to forge talents", "Таланты не выковались"),
                    subtitle: tr("Your choices are still staged", "Твой выбор всё ещё в наброске"),
                    type: .error,
                    actionLabel: tr("Retry", "Ещё раз"),
                    action: { [weak self] in self?.commitPending() }
                )
            }
        }
    }

    private struct CommitStep {
        let node: PassiveNode
        let targetRank: Int
    }

    private func commitPlan() -> [CommitStep] {
        var plan: [CommitStep] = []
        var resolved = unlockedIds
        var remainingRankOne = Set(pendingRanks.keys.filter { committedRank(for: $0) == 0 })

        // Pass 1 — first unlocks, BFS from the committed frontier (in tree order, so it's stable).
        while !remainingRankOne.isEmpty {
            var added: [String] = []
            for node in nodes where remainingRankOne.contains(node.id) {
                let reachable = node.isStartNode || (adjacency[node.id] ?? []).contains(where: { resolved.contains($0) })
                if reachable {
                    plan.append(CommitStep(node: node, targetRank: 1))
                    added.append(node.id)
                }
            }
            if added.isEmpty { break }
            for id in added { remainingRankOne.remove(id); resolved.insert(id) }
        }

        // Pass 2 — rank-ups, one call per rank step.
        for node in nodes {
            guard let target = pendingRanks[node.id] else { continue }
            let committed = committedRank(for: node.id)
            if committed == 0 && !resolved.contains(node.id) { continue }
            let startRank = max(1, committed)
            if target <= startRank { continue }
            for r in (startRank + 1)...target {
                plan.append(CommitStep(node: node, targetRank: r))
            }
        }
        return plan
    }

    private func applyStats(_ stats: PassiveStatsDelta) {
        if let hp = stats.maxHp { appState.currentCharacter?.maxHp = hp }
        if let armor = stats.armor { appState.currentCharacter?.armor = armor }
        if let mr = stats.magicResist { appState.currentCharacter?.magicResist = mr }
    }

    // MARK: - What a set of ranks gives

    /// Stat totals per stat for a rank map (rank per node id).
    func totals(ranks: [String: Int]) -> [TalentStatTotal] {
        var sums: [TalentStat: Double] = [:]
        var order: [TalentStat] = []
        for node in nodes {
            guard let r = ranks[node.id], r > 0, node.raisesStat else { continue }
            let s = node.talentStat
            if sums[s] == nil { order.append(s) }
            sums[s, default: 0] += node.statValue(atRank: r)
        }
        return order.map { TalentStatTotal(stat: $0, value: sums[$0] ?? 0) }
    }

    /// Committed ranks of every learned node.
    var committedRanks: [String: Int] {
        Dictionary(unlockedNodes.map { ($0.nodeId, $0.currentRankResolved) }, uniquingKeysWith: { a, _ in a })
    }

    /// Committed + staged ranks.
    var effectiveRanks: [String: Int] {
        var map = committedRanks
        for (id, r) in pendingRanks { map[id] = max(map[id] ?? 0, r) }
        return map
    }

    /// "+10% Max HP · +2 Magic resist · Rune: Frenzy" — what `ranks` adds over the committed tree.
    private func summary(for staged: [String: Int]) -> String {
        var parts: [String] = []
        var deltas: [TalentStat: Double] = [:]
        var order: [TalentStat] = []
        var runes: [String] = []
        for node in nodes {
            guard let target = staged[node.id] else { continue }
            let committed = committedRank(for: node.id)
            if node.raisesStat {
                let s = node.talentStat
                let d = node.statValue(atRank: target) - node.statValue(atRank: committed)
                if d != 0 {
                    if deltas[s] == nil { order.append(s) }
                    deltas[s, default: 0] += d
                }
            }
            if committed == 0, let rune = node.rune { runes.append(rune.name) }
        }
        for s in order { parts.append("\(s.format(deltas[s] ?? 0)) \(s.summaryName)") }
        for r in runes { parts.append(tr("Rune: \(r)", "Руна: \(r)")) }
        return parts.joined(separator: " · ")
    }

    /// Max HP preview: `maxHp` after `rank` ranks of `node` on top of the staged tree.
    /// Works back from the committed total (`maxHp = floor(base × (1 + hp% / 100))`).
    func maxHpPreview(node: PassiveNode, atRank rank: Int) -> (now: Int, next: Int)? {
        guard node.talentStat == .maxHp, let current = appState.currentCharacter?.maxHp else { return nil }
        let committedPct = totals(ranks: committedRanks).first(where: { $0.stat == .maxHp })?.value ?? 0
        let effectivePct = totals(ranks: effectiveRanks).first(where: { $0.stat == .maxHp })?.value ?? 0
        let base = Double(current) / (1 + committedPct / 100)
        let eff = effectiveRank(for: node.id)
        let nextPct = effectivePct - node.statValue(atRank: eff) + node.statValue(atRank: rank)
        let now = Int((base * (1 + effectivePct / 100)).rounded(.down))
        let next = Int((base * (1 + nextPct / 100)).rounded(.down))
        return (now, next)
    }

    // MARK: - Respec

    /// True when the next respec is free (unknown → assume paid, the server still prefers free).
    var respecIsFree: Bool { freeRespecAvailable == true }

    func requestRespec() {
        guard !unlockedNodes.isEmpty, !isMutating else { return }
        if !respecIsFree, (appState.currentCharacter?.gems ?? 0) < respecGemCost {
            appState.showToast(
                tr("Not enough gems", "Не хватает камней"),
                subtitle: tr("A reset costs \(respecGemCost) gems", "Сброс стоит \(respecGemCost) камней"),
                type: .info,
                actionLabel: "Shop",
                action: { [weak self] in self?.appState.mainPath.append(AppRoute.shop) }
            )
            return
        }
        showRespecConfirm = true
    }

    /// Refund every point. Free once a week, otherwise `respecGemCost` gems.
    func respec() {
        guard !isMutating else { return }
        isMutating = true

        Task { [weak self] in
            guard let self else { return }
            let result = await service.respec(characterId: characterId)
            isMutating = false
            showRespecConfirm = false
            guard let result, result.success else { return }
            passivePointsAvailable = result.passivePointsAvailable
            unlockedNodes = []
            pendingRanks.removeAll()
            recomputeDerived()
            if result.usedFreeRespec == true {
                freeRespecAvailable = false
                nextFreeRespecAt = Self.parseDate(result.nextFreeRespecAt)
            } else {
                // The free path answers gemsRemaining 0 — only the paid path carries the balance.
                appState.currentCharacter?.gems = result.gemsRemaining
            }
            appState.currentCharacter?.passivePointsAvailable = passivePointsAvailable
            if let stats = result.stats { applyStats(stats) }
            appState.showToast(
                tr("Talents reset", "Таланты сброшены"),
                subtitle: tr("+\(result.pointsRefunded) points back", "Вернулось очков: \(result.pointsRefunded)"),
                type: .success
            )
            SFXManager.shared.play(.uiConfirm)
        }
    }

    // MARK: - Helpers

    static func parseDate(_ iso: String?) -> Date? {
        guard let iso else { return nil }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: iso) { return d }
        return ISO8601DateFormatter().date(from: iso)
    }
}
