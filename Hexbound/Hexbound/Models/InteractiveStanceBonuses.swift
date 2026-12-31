//
//  InteractiveStanceBonuses.swift
//  Hexbound
//
//  Client-side mirror of STANCE_ZONES in backend/src/lib/game/balance.ts.
//
//  This file is DISPLAY-ONLY. The values here exist solely to render
//  informational text like "OFF +10%  CRIT +5%" on the picker tiles and
//  under the fighter cards. Combat resolution remains server-authoritative
//  — these numbers are NEVER consumed to compute damage, crit, or any
//  other formula on the client.
//
//  Source of truth: backend/src/lib/game/balance.ts → STANCE_ZONES.
//  If backend values ever change, update this file in the same PR.
//
//  Personality per zone (mirrors backend comment block):
//    head  = high risk / high reward (glass cannon)
//    chest = balanced (steady)
//    legs  = safe / mixed (no big payoff, no big penalty)
//

import Foundation

/// Static display data for body-zone stance bonuses. Pure value type —
/// no combat logic, no side effects.
enum InteractiveStanceBonuses {

    // MARK: - Attack zone bonuses
    //

    /// Headline (shortest) form used for the compact chip under the
    /// fighter card, where horizontal space is tight.
    static func attackBonusHeadline(for zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head:  return tr("OFF +10%", "АТК +10%")
        case .chest: return tr("OFF +5%", "АТК +5%")
        case .legs:  return tr("OFF +2%", "АТК +2%")
        }
    }

    // MARK: - Defense zone bonuses
    //

    static func defendBonusHeadline(for zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head:  return tr("DODGE +8%", "УКЛОН +8%")
        case .chest: return tr("DEF +10%", "ЗАЩ +10%")
        case .legs:  return tr("DEF +5%", "ЗАЩ +5%")
        }
    }

    // MARK: - Primary stat for v3.1 zone tiles
    //
    // Combat v3.1 (2026-05-03): zone tiles render a single big stat with a
    // plain-English word label below it ("+10% Damage" instead of the
    // codes "OFF +10% · CRIT +5%"). Secondary modifiers (crit %, the
    // smaller dodge bonus on legs) move to the long-press tooltip — they
    // exist, they matter for power users, but they don't fight the primary
    // stat for attention.
    //
    // The picked "primary" stat per zone is whichever modifier is strongest
    // and most decision-relevant:
    //   ATTACK head/chest/legs → damage % (the offensive headline)
    //   DEFEND head             → dodge chance (head defense IS dodge)
    //   DEFEND chest/legs       → damage taken reduction (the defensive headline)

    /// One big stat + plain-English label for rendering on a zone tile.
    struct ZoneStatDisplay {
        let value: String   // e.g. "+10%" / "−10%"
        let label: String   // e.g. "Damage" / "Dodge chance" / "Damage taken"
    }

    static func attackPrimary(for zone: InteractiveBodyZone) -> ZoneStatDisplay {
        switch zone {
        case .head:  return ZoneStatDisplay(value: "+10%", label: tr("Damage", "Урон"))
        case .chest: return ZoneStatDisplay(value: "+5%",  label: tr("Damage", "Урон"))
        case .legs:  return ZoneStatDisplay(value: "+2%",  label: tr("Damage", "Урон"))
        }
    }

    static func defendPrimary(for zone: InteractiveBodyZone) -> ZoneStatDisplay {
        switch zone {
        case .head:  return ZoneStatDisplay(value: "+8%",  label: tr("Dodge chance", "Шанс уклонения"))
        case .chest: return ZoneStatDisplay(value: "−10%", label: tr("Damage taken", "Получаемый урон"))
        case .legs:  return ZoneStatDisplay(value: "−5%",  label: tr("Damage taken", "Получаемый урон"))
        }
    }

    // MARK: - Zone asset names
    //
    // The equipment-slot icons live closest to the body-zone semantics,
    // and are already part of the shipping asset catalogue. Using them
    // here (rather than SF Symbols) honors the "assets instead of icons"
    // project rule.
    static func assetName(for zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head:  return "icon-helmet"
        case .chest: return "icon-chest"
        case .legs:  return "icon-legs"
        }
    }

    // MARK: - Tooltip copy
    //
    // Plain-language zone tooltips shown on long-press. These are the first
    // thing a new player reads to understand the high-risk/high-reward
    // personality of each zone. Keep under ~120 chars so the tooltip fits
    // in a two-line callout on iPhone SE width.

    /// Long-press tooltip for an attack-zone tile in the picker.
    static func attackTooltip(for zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head:
            return tr("High damage and crit chance. Easy to block if the enemy reads you.", "Большой урон и шанс крита. Легко блокируется, если враг тебя прочитал.")
        case .chest:
            return tr("Balanced damage. Reliable pick when you're unsure.", "Средний урон. Надёжный выбор, когда не уверен.")
        case .legs:
            return tr("Low damage, hardest to counter. Safe poke.", "Мало урона, зато трудно отбить. Безопасный тычок.")
        }
    }

    /// Long-press tooltip for a defense-zone tile in the picker.
    static func defendTooltip(for zone: InteractiveBodyZone) -> String {
        switch zone {
        case .head:
            return tr("High dodge chance — you can fully avoid the hit.", "Высокий шанс уклониться: удар может не задеть вовсе.")
        case .chest:
            return tr("Solid damage reduction. The safe defensive pick.", "Крепко режет урон. Безопасная защита.")
        case .legs:
            return tr("Mixed defense: some damage reduction plus a small dodge.", "Смешанная защита: немного режет урон и даёт малый шанс уклониться.")
        }
    }

    /// Long-press tooltip for the STANCE chip shown under a fighter card.
    /// Summarizes the bonus in plain words without the numeric shorthand.
    static func chipTooltip(kind: ChipKind, zone: InteractiveBodyZone?) -> String {
        guard let zone else {
            return kind == .attack
                ? tr("You haven't seen where they strike yet. Land 1–2 hits to reveal it.", "Ты ещё не видел, куда он бьёт. Попади 1–2 раза, и откроется.")
                : tr("Defense is hidden until the next exchange. Keep pressuring.", "Защита скрыта до следующего обмена. Дави дальше.")
        }
        switch kind {
        case .attack: return attackTooltip(for: zone)
        case .defend: return defendTooltip(for: zone)
        }
    }

    /// Small wrapper so the tooltip API is not coupled to SwiftUI. Mirrors
    /// `StanceBonusChip.Kind` without importing the view layer.
    enum ChipKind { case attack, defend }
}
