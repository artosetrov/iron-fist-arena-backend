import SwiftUI

@MainActor @Observable
final class CharacterViewModel {
    let appState: AppState
    private let service: CharacterService

    // Stat allocation tracking
    var pendingChanges: [StatType: Int] = [:]
    var isSaving = false
    var isRespeccing = false
    var isPrestiging = false
    var errorMessage: String?

    var hasChanges: Bool {
        pendingChanges.values.contains(where: { $0 != 0 })
    }

    var pointsSpent: Int {
        pendingChanges.values.reduce(0, +)
    }

    var availablePoints: Int {
        (appState.currentCharacter?.statPoints ?? 0) - pointsSpent
    }

    init(appState: AppState) {
        self.appState = appState
        self.service = CharacterService(appState: appState)
    }

    func currentValue(for stat: StatType) -> Int {
        guard let char = appState.currentCharacter else { return 0 }
        return stat.value(from: char) + (pendingChanges[stat] ?? 0)
    }

    func increment(_ stat: StatType) {
        guard availablePoints > 0 else { return }
        pendingChanges[stat, default: 0] += 1
    }

    func decrement(_ stat: StatType) {
        guard (pendingChanges[stat] ?? 0) > 0 else { return }
        pendingChanges[stat, default: 0] -= 1
    }

    func resetChanges() {
        pendingChanges.removeAll()
    }

    // MARK: - Derived Stat Helpers

    /// Primary derived stat label with its current (preview) value, updates live as you allocate
    func primaryDerivedLabel(for stat: StatType) -> String {
        guard let char = appState.currentCharacter else { return "" }

        let str = currentValue(for: .strength)
        let agi = currentValue(for: .agility)
        let vit = currentValue(for: .vitality)
        let end = currentValue(for: .endurance)
        let int_ = currentValue(for: .intelligence)
        let wis = currentValue(for: .wisdom)
        let luk = currentValue(for: .luck)
        let cha = currentValue(for: .charisma)

        switch stat {
        case .strength:
            switch char.characterClass {
            case .warrior: return "Damage \(Int(Double(str) * 1.5) + char.level * 2)"
            case .tank:    return "Damage \(Int(Double(str) * 1.2) + char.level * 2)"
            default:       return "Armor \(end * 2 + Int(Double(str) * 0.5))"
            }
        case .agility:
            if char.characterClass == .rogue {
                return "Damage \(Int(Double(agi) * 1.5) + char.level * 2)"
            }
            return String(format: "Dodge %.1f%%", Double(agi) * 0.3)
        case .vitality:
            // Gear Max HP rides on top of the stat formula: the card said
            // 170 while the bar said 180 with a +10 robe on (QA 2026-12-20,
            // B29). The server's maxHp holds the gear; the saved stats don't.
            let saved = 80 + (char.vitality ?? 0) * 5 + (char.endurance ?? 0) * 3
            let gearHp = max(0, char.maxHp - saved)
            return "HP \(80 + vit * 5 + end * 3 + gearHp)"
        case .endurance:
            return "Armor \(end * 2 + Int(Double(str) * 0.5))"
        case .intelligence:
            if char.characterClass == .mage {
                return "M.Dmg \(Int(Double(int_) * 1.5) + char.level * 2)"
            }
            return "M.Resist \(wis * 2 + Int(Double(int_) * 0.5))"
        case .wisdom:
            return "M.Resist \(wis * 2 + Int(Double(int_) * 0.5))"
        case .luck:
            return String(format: "Crit %.1f%%", Double(luk) * 0.5)
        case .charisma:
            return "Gold +\(cha)%"
        }
    }

    /// Accumulated benefit hints — scales with pending delta (1 pt → "+1.5 Dmg", 3 pts → "+4.5 Dmg")
    func perPointBenefits(for stat: StatType) -> [String] {
        guard let char = appState.currentCharacter else { return [] }
        let delta = pendingChanges[stat] ?? 0
        let n = Double(max(delta, 1)) // show per-1 when nothing allocated yet

        func fmt(_ v: Double) -> String {
            v.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", v)
                : String(format: "%.1f", v)
        }

        switch stat {
        case .strength:
            var r: [String] = []
            switch char.characterClass {
            case .warrior: r.append("+\(fmt(1.5 * n)) Dmg")
            case .tank:    r.append("+\(fmt(1.2 * n)) Dmg")
            default: break
            }
            r.append("+\(fmt(0.5 * n)) Armor")
            return r
        case .agility:
            var r: [String] = []
            if char.characterClass == .rogue { r.append("+\(fmt(1.5 * n)) Dmg") }
            r.append("+\(fmt(0.3 * n))% Dodge")
            return r
        case .vitality:
            return ["+\(fmt(5 * n)) HP"]
        case .endurance:
            return ["+\(fmt(3 * n)) HP", "+\(fmt(2 * n)) Armor"]
        case .intelligence:
            var r: [String] = []
            if char.characterClass == .mage { r.append("+\(fmt(1.5 * n)) Dmg") }
            r.append("+\(fmt(0.5 * n)) M.Resist")
            return r
        case .wisdom:
            return ["+\(fmt(2 * n)) M.Resist"]
        case .luck:
            return ["+\(fmt(0.5 * n))% Crit"]
        case .charisma:
            return ["+\(fmt(n))% Gold"]
        }
    }

    /// Prestige: server-authoritative, no optimistic update (level reset +
    /// talent wipe is too wide to fake). Ceremony: rankUp haptic + toast.
    func prestige() async {
        guard !isPrestiging else { return }
        isPrestiging = true
        defer { isPrestiging = false }
        pendingChanges.removeAll()
        guard let result = await service.prestige() else { return }
        HapticManager.rankUp()
        SFXManager.shared.play(.uiLevelUp)
        appState.showToast(
            "Prestige \(result.prestigeLevel)!",
            subtitle: "+\(Int(result.statBonusPercent.rounded()))% all stats · level reset to 1, gear kept",
            type: .rankUp
        )
    }

    func respecStats() {
        guard !isRespeccing else { return } // prevent double-tap
        isRespeccing = true
        pendingChanges.removeAll()
        HapticManager.success()

        // Snapshot for rollback
        let savedCharacter = appState.currentCharacter

        // Optimistic: reset all stats to 0 and return points immediately
        if var char = appState.currentCharacter {
            let stats: [Int] = [
                char.strength ?? 0, char.agility ?? 0,
                char.vitality ?? 0, char.endurance ?? 0,
                char.intelligence ?? 0, char.wisdom ?? 0,
                char.luck ?? 0, char.charisma ?? 0,
                char.statPoints ?? 0
            ]
            let totalPoints = stats.reduce(0, +)
            char.strength = 0; char.agility = 0; char.vitality = 0; char.endurance = 0
            char.intelligence = 0; char.wisdom = 0; char.luck = 0; char.charisma = 0
            char.statPoints = totalPoints
            appState.currentCharacter = char
        }

        // Fire API in background — server response will overwrite with authoritative values
        Task { [weak self] in
            guard let self else { return }
            let success = await service.respecStats()
            isRespeccing = false
            if !success {
                appState.currentCharacter = savedCharacter
                appState.showToast("Respec failed", subtitle: "Try again", type: .error)
            }
        }
    }

    func saveStats() {
        guard hasChanges else { return }
        isSaving = true

        // Build allocation dict: { "str": delta, ... } — delta values only
        var statChanges: [String: Int] = [:]
        for (stat, delta) in pendingChanges where delta > 0 {
            statChanges[stat.apiKey] = delta
        }

        // Snapshot for rollback
        let savedPending = pendingChanges
        let savedCharacter = appState.currentCharacter

        // Optimistic: apply deltas to Character immediately so UI shows new values
        if var char = appState.currentCharacter {
            for (stat, delta) in pendingChanges where delta > 0 {
                switch stat {
                case .strength:     char.strength     = (char.strength ?? 0) + delta
                case .agility:      char.agility      = (char.agility ?? 0) + delta
                case .vitality:     char.vitality     = (char.vitality ?? 0) + delta
                case .endurance:    char.endurance     = (char.endurance ?? 0) + delta
                case .intelligence: char.intelligence  = (char.intelligence ?? 0) + delta
                case .wisdom:       char.wisdom        = (char.wisdom ?? 0) + delta
                case .luck:         char.luck          = (char.luck ?? 0) + delta
                case .charisma:     char.charisma      = (char.charisma ?? 0) + delta
                }
            }
            char.statPoints = (char.statPoints ?? 0) - pointsSpent
            appState.currentCharacter = char
        }

        pendingChanges.removeAll()
        HapticManager.success()
        isSaving = false
        // Confirmation on the tap (it used to arrive a round trip later,
        // from the service).
        appState.showToast("Stats saved!", type: .info)

        // Fire API in background — server response will overwrite with authoritative values
        Task { [weak self] in
            guard let self else { return }
            let success = await service.allocateStats(statChanges: statChanges)
            if !success {
                // Revert both Character and pending on failure. The service
                // already showed the error toast — no second one here.
                appState.currentCharacter = savedCharacter
                pendingChanges = savedPending
            }
        }
    }
}
