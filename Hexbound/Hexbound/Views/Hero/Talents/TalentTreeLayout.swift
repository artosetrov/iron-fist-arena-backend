//
//  TalentTreeLayout.swift
//  Hexbound
//
//  The forged talent tree (2026-12-18, Art's "Talent tree" canvas): where every
//  node sits, what kind of node it is, which lane (banner) it belongs to and how
//  its links are drawn — plus the player-facing words for what a node gives.
//  Pure data, built once per tree; no view code.
//
//  Layout (design space 402 pt wide, scaled to the screen width):
//    runes        y  46   above the foundation stat they hang from
//    foundation   y 132   evenly spread
//    banners      y 194   one per lane, the lane name under it
//    lane rows    y 346 / 458 / 570   a lane = one column of talents
//    keystones    under the lane(s) they grow from
//    ultimates    under their keystone
//  Lanes are ordered by the foundation stats that feed them, so links fall
//  straight down instead of crossing the tree.
//

import SwiftUI

// MARK: - Node kind

enum TalentNodeKind: Equatable {
    case rune, stat, talent, keystone, ultimate

    /// Kind from the node key (`<class>.<group>.<slug>`), tier as the fallback.
    init(node: PassiveNode) {
        let parts = node.nodeKey.split(separator: ".")
        let group = parts.count > 1 ? String(parts[1]) : ""
        switch group {
        case "rune": self = .rune
        case "found": self = .stat
        case "key": self = .keystone
        case "ult": self = .ultimate
        default:
            if node.tier >= 4 { self = .ultimate }
            else if node.tier == 3 { self = .keystone }
            else if node.isStartNode { self = .stat }
            else { self = .talent }
        }
    }

    /// Footprint of the node art in the tree (the label hangs under it).
    var box: CGSize {
        switch self {
        case .rune: return CGSize(width: 40, height: 44)
        case .stat: return CGSize(width: 54, height: 54)
        case .talent: return CGSize(width: 62, height: 62)
        case .keystone: return CGSize(width: 74, height: 74)
        case .ultimate: return CGSize(width: 100, height: 98)
        }
    }

    /// Painted frame (`Assets.xcassets/TalentTree`); runes are bare stones.
    var frameAsset: String? {
        switch self {
        case .rune: return nil
        case .stat: return "talent-frame-stat"
        case .talent: return "talent-frame-talent"
        case .keystone: return "talent-frame-keystone"
        case .ultimate: return "talent-frame-ultimate"
        }
    }

    /// The frame's opening: centre (fraction of the box) and the socket's
    /// diameter (fraction of the width). From `scripts/talent_tree_assets.py`,
    /// the socket a touch wider than the opening so it tucks under the ring.
    var socket: (center: CGPoint, diameter: CGFloat) {
        switch self {
        case .rune: return (CGPoint(x: 0.5, y: 0.5), 0)
        case .stat: return (CGPoint(x: 0.5, y: 0.495), 0.667)
        case .talent: return (CGPoint(x: 0.501, y: 0.499), 0.677)
        case .keystone: return (CGPoint(x: 0.497, y: 0.501), 0.676)
        case .ultimate: return (CGPoint(x: 0.497, y: 0.54), 0.62)
        }
    }

    var cardTag: String {
        switch self {
        case .rune: return tr("RUNE", "РУНА")
        case .stat: return tr("STAT", "СТАТ")
        case .talent: return tr("TALENT", "ТАЛАНТ")
        case .keystone: return tr("KEYSTONE", "КЛЮЧЕВОЙ")
        case .ultimate: return tr("ULTIMATE", "УЛЬТА")
        }
    }
}

// MARK: - Lanes

struct TalentLaneStyle: Equatable {
    let name: String
    let banner: String?
    let color: Color
}

struct TalentLane: Identifiable, Equatable {
    /// Id of the lane's top node.
    let id: String
    let style: TalentLaneStyle
    /// Column centre in tree space.
    let x: CGFloat
    /// Talent node ids, top → bottom.
    let nodeIds: [String]
}

enum TalentLaneCatalog {
    /// Lane by its top node — the warrior's Crusader group is two columns, Resilience and Faith.
    static let byTopNode: [String: TalentLaneStyle] = [
        "warrior.crus.fortitude": .init(name: tr("RESILIENCE", "СТОЙКОСТЬ"), banner: "talent-banner-warrior-resilience", color: DarkFantasyTheme.talentLaneResilience),
        "warrior.crus.iron_will": .init(name: tr("FAITH", "ВЕРА"), banner: "talent-banner-warrior-faith", color: DarkFantasyTheme.talentLaneFaith),
        "warrior.exec.ruthless": .init(name: tr("EXECUTIONER", "ПАЛАЧ"), banner: "talent-banner-warrior-exec", color: DarkFantasyTheme.talentLaneExecutioner),
        "warrior.berserk.rage": .init(name: tr("BERSERKER", "БЕРСЕРК"), banner: "talent-banner-warrior-berserk", color: DarkFantasyTheme.talentLaneBerserker),
        "rogue.asn.backstab": .init(name: tr("ASSASSIN", "АССАСИН"), banner: "talent-banner-rogue-asn", color: DarkFantasyTheme.talentLaneAssassin),
        "rogue.duel.parry": .init(name: tr("DUELIST", "ДУЭЛЯНТ"), banner: "talent-banner-rogue-duel", color: DarkFantasyTheme.talentLaneDuelist),
        "rogue.sab.toxin": .init(name: tr("SABOTEUR", "ДИВЕРСАНТ"), banner: "talent-banner-rogue-sab", color: DarkFantasyTheme.talentLaneSaboteur),
        "mage.pyro.kindle": .init(name: tr("PYROMANCER", "ПИРОМАНТ"), banner: "talent-banner-mage-pyro", color: DarkFantasyTheme.talentLanePyromancer),
        "mage.arc.focus_flow": .init(name: tr("ARCANIST", "АРКАНИСТ"), banner: "talent-banner-mage-arc", color: DarkFantasyTheme.talentLaneArcanist),
        "mage.cryo.frost": .init(name: tr("CRYOMANCER", "КРИОМАНТ"), banner: "talent-banner-mage-cryo", color: DarkFantasyTheme.talentLaneCryomancer),
        "tank.prot.cleave": .init(name: tr("PROTECTOR", "ЗАЩИТНИК"), banner: "talent-banner-tank-prot", color: DarkFantasyTheme.talentLaneProtector),
        "tank.ward.shield": .init(name: tr("WARDEN", "СМОТРИТЕЛЬ"), banner: "talent-banner-tank-ward", color: DarkFantasyTheme.talentLaneWarden),
        "tank.jug.fortify": .init(name: tr("JUGGERNAUT", "ДЖАГГЕРНАУТ"), banner: "talent-banner-tank-jug", color: DarkFantasyTheme.talentLaneJuggernaut),
    ]

    /// Path names by key group (SKILL_TREE_DESIGN_V2.md) — keystones, ultimates and unknown lanes.
    static let groupStyle: [String: TalentLaneStyle] = [
        "berserk": .init(name: tr("BERSERKER", "БЕРСЕРК"), banner: nil, color: DarkFantasyTheme.talentLaneBerserker),
        "crus": .init(name: tr("CRUSADER", "ПОБОРНИК"), banner: nil, color: DarkFantasyTheme.talentLaneCrusader),
        "exec": .init(name: tr("EXECUTIONER", "ПАЛАЧ"), banner: nil, color: DarkFantasyTheme.talentLaneExecutioner),
        "asn": .init(name: tr("ASSASSIN", "АССАСИН"), banner: nil, color: DarkFantasyTheme.talentLaneAssassin),
        "duel": .init(name: tr("DUELIST", "ДУЭЛЯНТ"), banner: nil, color: DarkFantasyTheme.talentLaneDuelist),
        "sab": .init(name: tr("SABOTEUR", "ДИВЕРСАНТ"), banner: nil, color: DarkFantasyTheme.talentLaneSaboteur),
        "pyro": .init(name: tr("PYROMANCER", "ПИРОМАНТ"), banner: nil, color: DarkFantasyTheme.talentLanePyromancer),
        "arc": .init(name: tr("ARCANIST", "АРКАНИСТ"), banner: nil, color: DarkFantasyTheme.talentLaneArcanist),
        "cryo": .init(name: tr("CRYOMANCER", "КРИОМАНТ"), banner: nil, color: DarkFantasyTheme.talentLaneCryomancer),
        "prot": .init(name: tr("PROTECTOR", "ЗАЩИТНИК"), banner: nil, color: DarkFantasyTheme.talentLaneProtector),
        "ward": .init(name: tr("WARDEN", "СМОТРИТЕЛЬ"), banner: nil, color: DarkFantasyTheme.talentLaneWarden),
        "jug": .init(name: tr("JUGGERNAUT", "ДЖАГГЕРНАУТ"), banner: nil, color: DarkFantasyTheme.talentLaneJuggernaut),
    ]

    static let foundation = TalentLaneStyle(name: tr("FOUNDATION", "ОСНОВА"), banner: nil, color: DarkFantasyTheme.talentLaneNeutral)

    static func group(of nodeKey: String) -> String {
        let parts = nodeKey.split(separator: ".")
        return parts.count > 1 ? String(parts[1]) : ""
    }

    static func style(topNodeKey: String) -> TalentLaneStyle {
        if let s = byTopNode[topNodeKey] { return s }
        let g = group(of: topNodeKey)
        return groupStyle[g] ?? .init(name: g.uppercased(), banner: nil, color: DarkFantasyTheme.talentLaneNeutral)
    }
}

// MARK: - Links

enum TalentEdgeShape: Equatable {
    /// Plain straight link.
    case line
    /// Dotted chain from a foundation stat to its lesser rune.
    case chain
    /// A weak cross-lane link that skips a lane: drawn as an arc over the row.
    case bridge
}

struct TalentEdge: Identifiable, Equatable {
    let id: String
    let from: String
    let to: String
    let shape: TalentEdgeShape
}

// MARK: - Layout

struct TalentTreeLayout {
    static let designWidth: CGFloat = 402
    static let runeY: CGFloat = 46
    static let statY: CGFloat = 132
    static let bannerTop: CGFloat = 194
    static let bannerSize = CGSize(width: 46, height: 60)
    static let laneNameY: CGFloat = 266
    static let firstLaneRowY: CGFloat = 346
    static let laneRowPitch: CGFloat = 112

    let width: CGFloat
    let height: CGFloat
    private(set) var positions: [String: CGPoint] = [:]
    private(set) var kinds: [String: TalentNodeKind] = [:]
    private(set) var lanes: [TalentLane] = []
    /// Talent node → its lane index.
    private(set) var laneIndex: [String: Int] = [:]
    /// Keystone / ultimate → the path it crowns ("BERSERKER", "CRUSADER").
    private(set) var crownStyle: [String: TalentLaneStyle] = [:]
    private(set) var edges: [TalentEdge] = []
    /// Undirected neighbours.
    private(set) var adjacency: [String: [String]] = [:]
    /// Emblem per node: its rune stone (runes, keystones, ultimates) or its
    /// talent icon (`Assets.xcassets/Talents`, "rogue.found.agility" → "talent-rogue-found-agility").
    private(set) var icons: [String: String] = [:]

    init(nodes: [PassiveNode], connections: [PassiveConnection], width: CGFloat) {
        let scale = max(width, 1) / TalentTreeLayout.designWidth
        self.width = width

        var adj: [String: [String]] = [:]
        for c in connections {
            adj[c.fromId, default: []].append(c.toId)
            adj[c.toId, default: []].append(c.fromId)
        }
        adjacency = adj
        let byId = Dictionary(nodes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for n in nodes { kinds[n.id] = TalentNodeKind(node: n) }
        let kindsLocal = kinds
        func ids(_ k: TalentNodeKind) -> [PassiveNode] { nodes.filter { kindsLocal[$0.id] == k } }

        // Fallback x from the backend grid, for anything the rules below can't place.
        let xs = nodes.map(\.positionX)
        let minX = xs.min() ?? 0
        let maxX = xs.max() ?? 1
        func gridX(_ n: PassiveNode) -> CGFloat {
            let span = max(maxX - minX, 1)
            return 50 + CGFloat((n.positionX - minX) / span) * (TalentTreeLayout.designWidth - 100)
        }
        var x: [String: CGFloat] = [:]
        var y: [String: CGFloat] = [:]
        func meanX(_ list: [String]) -> CGFloat? {
            let v = list.compactMap { x[$0] }
            return v.isEmpty ? nil : v.reduce(0, +) / CGFloat(v.count)
        }

        // Foundation: evenly spread.
        let stats = ids(.stat).sorted { $0.positionX < $1.positionX }
        for (i, n) in stats.enumerated() {
            x[n.id] = stats.count > 1 ? 50 + CGFloat(i) * (TalentTreeLayout.designWidth - 100) / CGFloat(stats.count - 1) : TalentTreeLayout.designWidth / 2
            y[n.id] = TalentTreeLayout.statY
        }

        // Runes: over the stat they hang from.
        for n in ids(.rune) {
            let parents = (adj[n.id] ?? []).filter { kindsLocal[$0] == .stat }
            x[n.id] = meanX(parents) ?? gridX(n)
            y[n.id] = TalentTreeLayout.runeY
        }

        // Lanes: one column of talents each, ordered by the stats that feed them.
        let talents = ids(.talent)
        var columns: [Double: [PassiveNode]] = [:]
        for n in talents { columns[n.positionX, default: []].append(n) }
        let rowYs = Array(Set(talents.map(\.positionY))).sorted()
        struct Column { let nodes: [PassiveNode]; let order: CGFloat }
        var cols: [Column] = columns.values.map { list in
            let sorted = list.sorted { $0.positionY < $1.positionY }
            let feeders = sorted.flatMap { (adj[$0.id] ?? []).filter { kindsLocal[$0] == .stat } }
            let order = meanX(feeders) ?? gridX(sorted[0])
            return Column(nodes: sorted, order: order)
        }
        cols.sort { $0.order < $1.order }
        let laneCount = cols.count
        let margin: CGFloat = laneCount >= 4 ? 52 : 67
        var builtLanes: [TalentLane] = []
        // Locals while building: a closure may not capture `self` before `height` is set.
        var laneOf: [String: Int] = [:]
        var crowns: [String: TalentLaneStyle] = [:]
        for (i, col) in cols.enumerated() {
            let lx = laneCount > 1 ? margin + CGFloat(i) * (TalentTreeLayout.designWidth - 2 * margin) / CGFloat(laneCount - 1) : TalentTreeLayout.designWidth / 2
            for n in col.nodes {
                x[n.id] = lx
                let row = rowYs.firstIndex(of: n.positionY) ?? 0
                y[n.id] = TalentTreeLayout.firstLaneRowY + CGFloat(row) * TalentTreeLayout.laneRowPitch
                laneOf[n.id] = i
            }
            let top = col.nodes[0]
            builtLanes.append(TalentLane(id: top.id, style: TalentLaneCatalog.style(topNodeKey: top.nodeKey), x: lx * scale, nodeIds: col.nodes.map(\.id)))
        }
        lanes = builtLanes
        laneIndex = laneOf

        let lastRowY = TalentTreeLayout.firstLaneRowY + CGFloat(max(rowYs.count, 1) - 1) * TalentTreeLayout.laneRowPitch
        let keystoneY = lastRowY + 120
        let ultimateY = keystoneY + 136

        // Keystones under the lane(s) they grow from; the path they crown by key group.
        for n in ids(.keystone) {
            let parents = (adj[n.id] ?? []).filter { kindsLocal[$0] == .talent }
            x[n.id] = meanX(parents) ?? gridX(n)
            y[n.id] = keystoneY
            let groups = Set(parents.compactMap { byId[$0].map { TalentLaneCatalog.group(of: $0.nodeKey) } })
            if groups.count == 1, let g = groups.first, let s = TalentLaneCatalog.groupStyle[g] {
                crowns[n.id] = s
            } else if let lane = parents.compactMap({ laneOf[$0] }).first {
                crowns[n.id] = builtLanes[lane].style
            }
        }
        // Ultimates under their keystone.
        for n in ids(.ultimate) {
            let parents = (adj[n.id] ?? []).filter { kindsLocal[$0] == .keystone }
            x[n.id] = meanX(parents) ?? gridX(n)
            y[n.id] = ultimateY
            if let p = parents.first, let s = crowns[p] { crowns[n.id] = s }
        }
        crownStyle = crowns

        for n in nodes {
            positions[n.id] = CGPoint(x: (x[n.id] ?? gridX(n)) * scale, y: y[n.id] ?? TalentTreeLayout.statY)
            if let r = n.rune, UIImage(named: r.asset) != nil {
                icons[n.id] = r.asset
            } else {
                let asset = "talent-" + n.nodeKey
                    .replacingOccurrences(of: ".", with: "-")
                    .replacingOccurrences(of: "_", with: "-")
                if UIImage(named: asset) != nil { icons[n.id] = asset }
            }
        }
        height = ultimateY + 130

        // Links.
        var seen = Set<String>()
        var built: [TalentEdge] = []
        for c in connections {
            guard byId[c.fromId] != nil, byId[c.toId] != nil else { continue }
            let key = [c.fromId, c.toId].sorted().joined(separator: "|")
            guard seen.insert(key).inserted else { continue }
            let shape: TalentEdgeShape
            if kindsLocal[c.fromId] == .rune || kindsLocal[c.toId] == .rune {
                shape = .chain
            } else if let a = laneOf[c.fromId], let b = laneOf[c.toId], abs(a - b) > 1 {
                shape = .bridge
            } else {
                shape = .line
            }
            built.append(TalentEdge(id: key, from: c.fromId, to: c.toId, shape: shape))
        }
        edges = built
    }

    /// Top of the lane banners and the lane name row (tree space).
    var bannerTop: CGFloat { Self.bannerTop }
    var laneNameY: CGFloat { Self.laneNameY }

    /// The drawn path of a link between two node centres.
    func path(for edge: TalentEdge) -> Path {
        var p = Path()
        guard let a = positions[edge.from], let b = positions[edge.to] else { return p }
        p.move(to: a)
        if edge.shape == .bridge {
            let lift = min(a.y, b.y) - 64
            let dir: CGFloat = b.x > a.x ? 1 : -1
            p.addCurve(
                to: b,
                control1: CGPoint(x: a.x + 26 * dir, y: lift),
                control2: CGPoint(x: b.x - 26 * dir, y: lift)
            )
        } else {
            p.addLine(to: b)
        }
        return p
    }

    /// Path name for a node's card tag: the lane of a talent, the path a
    /// keystone or ultimate crowns, FOUNDATION for stats and runes.
    func pathStyle(of nodeId: String) -> TalentLaneStyle {
        if let i = laneIndex[nodeId] { return lanes[i].style }
        if let s = crownStyle[nodeId] { return s }
        return TalentLaneCatalog.foundation
    }
}

// MARK: - What a node gives

/// The stat a node raises, from its bonus type. Values are per rank: rank r
/// gives `bonusValue × r` (`build-stats.ts`).
enum TalentStat: Hashable {
    case maxHp, armor, armorPct, resist, resistPct, crit, dodge, damage, flatDamage, damageReduction, lifesteal, cooldowns, other

    init(bonusType: String) {
        switch bonusType {
        case "percent_hp": self = .maxHp
        case "flat_armor": self = .armor
        case "percent_armor": self = .armorPct
        case "flat_magic_resist": self = .resist
        case "percent_magic_resist": self = .resistPct
        case "flat_crit_chance": self = .crit
        case "flat_dodge_chance": self = .dodge
        case "percent_damage": self = .damage
        case "flat_damage": self = .flatDamage
        case "damage_reduction": self = .damageReduction
        case "lifesteal": self = .lifesteal
        case "cooldown_reduction": self = .cooldowns
        default: self = .other
        }
    }

    var name: String {
        switch self {
        case .maxHp: return tr("Max HP", "Макс. здоровье")
        case .armor, .armorPct: return tr("Armor", "Броня")
        case .resist, .resistPct: return tr("Magic resist", "Защита от магии")
        case .crit: return tr("Crit chance", "Шанс крита")
        case .dodge: return tr("Dodge chance", "Шанс уклонения")
        case .damage, .flatDamage: return tr("Damage", "Урон")
        case .damageReduction: return tr("Damage reduction", "Снижение урона")
        case .lifesteal: return tr("Life steal", "Вампиризм")
        case .cooldowns: return tr("Cooldowns", "Перезарядка")
        case .other: return tr("Bonus", "Бонус")
        }
    }

    /// Word in the "what changed" line: "+10% Max HP · +5% DR".
    var summaryName: String {
        switch self {
        case .damageReduction: return tr("DR", "Сниж.")
        case .crit: return tr("Crit", "Крит")
        case .dodge: return tr("Dodge", "Уклон")
        default: return name
        }
    }

    /// Short word for the label under a node.
    var short: String {
        switch self {
        case .maxHp: return tr("HP", "Здоровье")
        case .armor, .armorPct: return tr("Armor", "Броня")
        case .resist, .resistPct: return tr("Resist", "Сопрот.")
        case .crit: return tr("Crit", "Крит")
        case .dodge: return tr("Dodge", "Уклон")
        case .damage, .flatDamage: return tr("Dmg", "Урон")
        case .damageReduction: return tr("DR", "Сниж.")
        case .lifesteal: return tr("Leech", "Вамп.")
        case .cooldowns: return tr("CDR", "КД")
        case .other: return ""
        }
    }

    var isPercent: Bool {
        switch self {
        case .armor, .resist, .flatDamage, .other: return false
        default: return true
        }
    }

    /// Dice fights have no cooldowns: cooldown reduction does nothing there
    /// (`diceHitProfile` in combat.ts).
    var isDeadInDice: Bool { self == .cooldowns }

    /// Grouping on the BUILD sheet.
    var group: String {
        switch self {
        case .maxHp, .armor, .armorPct, .resist, .resistPct, .damageReduction, .dodge: return tr("DEFENSE", "ЗАЩИТА")
        case .damage, .flatDamage, .crit: return tr("OFFENSE", "АТАКА")
        case .lifesteal: return tr("SUSTAIN", "ЖИВУЧЕСТЬ")
        case .cooldowns: return tr("NO EFFECT IN DICE FIGHTS", "В БОЮ НА КОСТЯХ НЕ РАБОТАЕТ")
        case .other: return tr("OTHER", "ПРОЧЕЕ")
        }
    }

    /// "+5%", "+2", "−5%" (cooldowns read as a reduction).
    func format(_ value: Double) -> String {
        let num = value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
        let sign = self == .cooldowns ? "−" : "+"
        return sign + num + (isPercent ? "%" : "")
    }

    /// One plain line on what the value means in a fight.
    func meaning(_ value: Double) -> String {
        let v = format(value).dropFirst()
        switch self {
        case .maxHp: return tr("More health in every fight.", "Больше здоровья в каждом бою.")
        case .armor, .armorPct: return tr("Physical hits you take land softer.", "Физические удары по тебе слабее.")
        case .resist, .resistPct: return tr("Spells and magic hits hurt less.", "Заклинания и магические удары бьют слабее.")
        case .crit: return tr("Your strikes crit more often: \(v) chance.", "Твои удары чаще критуют: шанс \(v).")
        case .dodge: return tr("Strikes at you miss more often: \(v) dodge.", "По тебе чаще мажут: уклон \(v).")
        case .damage, .flatDamage: return tr("Every strike you land hits \(v) harder.", "Каждый твой удар сильнее на \(v).")
        case .damageReduction: return tr("Every hit you take is \(v) weaker.", "Каждый удар по тебе слабее на \(v).")
        case .lifesteal: return tr("You heal for \(v) of the damage you deal.", "Лечишься на \(v) от нанесённого урона.")
        case .cooldowns: return tr("Dice fights have no cooldowns: today this does nothing.", "В бою на костях перезарядок нет: сейчас это ничего не даёт.")
        case .other: return ""
        }
    }
}

/// One stat's total over a set of ranks (BUILD sheet, Max HP preview).
struct TalentStatTotal: Identifiable, Equatable {
    let stat: TalentStat
    let value: Double
    var id: TalentStat { stat }
}

extension PassiveNode {
    var talentStat: TalentStat { TalentStat(bonusType: bonusType) }

    /// What the node gives at a rank (0 when the node raises nothing — lesser runes).
    func statValue(atRank rank: Int) -> Double {
        (bonusValue ?? 0) * Double(max(rank, 0))
    }

    var raisesStat: Bool { talentStat != .other && (bonusValue ?? 0) != 0 }

    /// Name on the card: a rune node shows its rune's name ("Wrath", not "Wrath Rune").
    var cardName: String {
        if TalentNodeKind(node: self) == .rune, let r = rune { return r.name }
        return name
    }

    /// Short label under a keystone or ultimate: "CHAMPION", "UNLEASH", "SHADOW REAPER".
    var crownLabel: String {
        var n = name
        for mark in ["'s ", "’s "] {
            if let r = n.range(of: mark) { n = String(n[..<r.lowerBound]) }
        }
        let words = n.split(separator: " ")
        if words.count >= 3, let first = words.first { n = String(first) }
        return n.uppercased()
    }
}
