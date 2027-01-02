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

    /// What a stat gives now, worn gear included, live as points are placed.
    /// HP, armor and resist start from the server's own numbers, which hold the
    /// gear; damage, crit and dodge are counted (`HeroMath`).
    func primaryDerivedLabel(for stat: StatType, gear: [String: Int]) -> String {
        guard let char = appState.currentCharacter else { return "" }
        let math = HeroMath(of: char, gear: gear, extra: pendingChanges)
        func added(_ stat: StatType) -> Int { pendingChanges[stat] ?? 0 }
        let armor = (char.armor ?? 0) + added(.endurance) * 2 + Int(Double(added(.strength)) * 0.5)
        let resist = (char.magicResist ?? 0) + added(.wisdom) * 2 + Int(Double(added(.intelligence)) * 0.5)

        switch stat {
        case .strength:
            return [.warrior, .tank].contains(char.characterClass) ? tr("Damage \(math.damage)", "Урон \(math.damage)") : tr("Armor \(armor)", "Броня \(armor)")
        case .agility:
            return char.characterClass == .rogue ? tr("Damage \(math.damage)", "Урон \(math.damage)") : String(format: tr("Dodge %.1f%%", "Уклон %.1f%%"), math.dodge)
        case .vitality:
            return tr("HP \(char.maxHp + added(.vitality) * 5 + added(.endurance) * 3)", "Здоровье \(char.maxHp + added(.vitality) * 5 + added(.endurance) * 3)")
        case .endurance:
            return tr("Armor \(armor)", "Броня \(armor)")
        case .intelligence:
            return char.characterClass == .mage ? tr("M.Dmg \(math.damage)", "Маг. урон \(math.damage)") : tr("M.Resist \(resist)", "Маг. защита \(resist)")
        case .wisdom:
            return tr("M.Resist \(resist)", "Маг. защита \(resist)")
        case .luck:
            return String(format: tr("Crit %.1f%%", "Крит %.1f%%"), math.crit)
        case .charisma:
            return tr("Gold +\(currentValue(for: .charisma))%", "Золото +\(currentValue(for: .charisma))%")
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
            case .warrior: r.append(tr("+\(fmt(HeroMath.warriorDamage * n)) Dmg", "+\(fmt(HeroMath.warriorDamage * n)) урон"))
            case .tank:    r.append(tr("+\(fmt(HeroMath.tankDamage * n)) Dmg", "+\(fmt(HeroMath.tankDamage * n)) урон"))
            default: break
            }
            r.append(tr("+\(fmt(0.5 * n)) Armor", "+\(fmt(0.5 * n)) броня"))
            return r
        case .agility:
            var r: [String] = []
            if char.characterClass == .rogue { r.append(tr("+\(fmt(HeroMath.rogueDamage * n)) Dmg", "+\(fmt(HeroMath.rogueDamage * n)) урон")) }
            r.append(tr("+\(fmt(HeroMath.dodgePerAgility * n))% Dodge", "+\(fmt(HeroMath.dodgePerAgility * n))% уклон"))
            return r
        case .vitality:
            return [tr("+\(fmt(5 * n)) HP", "+\(fmt(5 * n)) здоровье")]
        case .endurance:
            return [tr("+\(fmt(3 * n)) HP", "+\(fmt(3 * n)) здоровье"), tr("+\(fmt(2 * n)) Armor", "+\(fmt(2 * n)) броня")]
        case .intelligence:
            var r: [String] = []
            if char.characterClass == .mage { r.append(tr("+\(fmt(HeroMath.mageDamage * n)) Dmg", "+\(fmt(HeroMath.mageDamage * n)) урон")) }
            r.append(tr("+\(fmt(0.5 * n)) M.Resist", "+\(fmt(0.5 * n)) маг. защита"))
            return r
        case .wisdom:
            return [tr("+\(fmt(2 * n)) M.Resist", "+\(fmt(2 * n)) маг. защита")]
        case .luck:
            return [tr("+\(fmt(HeroMath.critPerLuck * n))% Crit", "+\(fmt(HeroMath.critPerLuck * n))% крит")]
        case .charisma:
            return [tr("+\(fmt(n))% Gold", "+\(fmt(n))% золото")]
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
            tr("Prestige \(result.prestigeLevel)!", "Престиж \(result.prestigeLevel)!"),
            subtitle: tr("+\(Int(result.statBonusPercent.rounded()))% all stats · level reset to 1, gear kept", "+\(Int(result.statBonusPercent.rounded()))% ко всем характеристикам · уровень снова 1, вещи остались"),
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
                appState.showToast(tr("Respec failed", "Сброс не удался"), subtitle: tr("Try again", "Ещё раз"), type: .error)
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
        appState.showToast(tr("Stats saved!", "Характеристики сохранены!"), type: .info)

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
