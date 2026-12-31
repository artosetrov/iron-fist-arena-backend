import Foundation

// MARK: - SFX Catalog

/// All available sound effects in the game.
/// Audio files go in the bundle as `<rawValue>.caf` (ALAC, lossless). A `.wav` with the same name is also found.
/// If a file is missing, SFXManager silently skips it (no crash).
@MainActor
enum SFX: String, CaseIterable {
    // UI — general
    case uiTap = "ui_tap"
    case uiTapHeavy = "ui_tap_heavy"
    case uiOpen = "ui_open"
    case uiClose = "ui_close"
    case uiTransition = "ui_transition"
    case uiBack = "ui_back"
    case uiConfirm = "ui_confirm"
    case uiCancel = "ui_cancel"
    case uiError = "ui_error"
    case uiToggle = "ui_toggle"
    case uiSlide = "ui_slide"

    // UI — specific screens
    case uiPurchase = "ui_purchase"
    case uiEquip = "ui_equip"
    case uiUnequip = "ui_unequip"
    case uiSell = "ui_sell"
    case uiUpgradeSuccess = "ui_upgrade_success"
    case uiUpgradeFail = "ui_upgrade_fail"
    case uiLevelUp = "ui_level_up"
    case uiQuestComplete = "ui_quest_complete"
    case uiRewardClaim = "ui_reward_claim"

    // Battle result
    case battleVictory = "battle_victory"
    case battleDefeat = "battle_defeat"
    case battleDraw = "battle_draw"
    case battleStart = "battle_start"

    // Combat — hits
    case hitPhysical = "hit_physical"
    case hitMagical = "hit_magical"
    case hitCritical = "hit_critical"
    case hitPoison = "hit_poison"
    case hitRogue = "hit_rogue"
    case hitTrue = "hit_true"

    // Combat — actions
    case combatBlock = "combat_block"
    case combatMiss = "combat_miss"
    case combatDodge = "combat_dodge"
    case combatPoison = "combat_poison"
    case combatHeal = "combat_heal"
    case combatDeath = "combat_death"
    case combatSpecial = "combat_special"
    case combatShield = "combat_shield"
    case combatBuff = "combat_buff"

    // Dungeon
    case dungeonEnter = "dungeon_enter"
    case dungeonFloorComplete = "dungeon_floor_complete"
    case dungeonBossAppear = "dungeon_boss_appear"
    case dungeonDoorOpen = "dungeon_door_open"
    case dungeonDoorClose = "dungeon_door_close"
    case dungeonGateClose = "dungeon_gate_close"
    case dungeonUnlock = "dungeon_unlock"

    // Ambient — weather
    case thunderRumble = "thunder_rumble"
    case rainAmbient = "rain_ambient"

    // Atmospheric — Arena
    case crowdRoar = "crowd_roar"          // Arena entrance burst
    case warDrums = "war_drums"            // Pre-fight anticipation
    case gongHit = "gong_hit"              // Match start punctuation

    // Atmospheric — Shop & Economy
    case coinsJingle = "coins_jingle"      // Purchase confirmation
    case merchantGreet = "merchant_greet"  // Shop open (cloth + bell)
    case pouchDrop = "pouch_drop"          // Gold transaction

    // Atmospheric — Inventory & Forge
    case armorClink = "armor_clink"        // Metal equip
    case clothRustle = "cloth_rustle"      // Cloth/accessory equip
    case magicShimmer = "magic_shimmer"    // Relic/ring equip
    case anvilStrike = "anvil_strike"      // Upgrade hammer hit
    case enchantGlow = "enchant_glow"      // Successful enchant

    // Atmospheric — Dungeon
    case creatureGrowl = "creature_growl"  // Pre-boss tension
    case rockCrumble = "rock_crumble"      // Floor collapse / gate
    case chainRattle = "chain_rattle"      // Gate unlock chains
    case footstepStone = "footstep_stone"  // Dungeon movement
    case footstepWood = "footstep_wood"    // Building entry

    // Atmospheric — Rewards & Ceremonies
    case epicHornFanfare = "epic_horn_fanfare"  // Level up / rank up
    case sealStamp = "seal_stamp"              // Achievement unlocked: a brass fanfare, nowhere else
    case quillScratch = "quill_scratch"        // The Chronicler writes the name down
    case stampSlam = "stamp_slam"              // A name, SLAIN or the hero comes down hard
    case waxStamp = "wax_stamp"                // …and seals it
    case scrollUnfurl = "scroll_unfurl"        // Quest list open
    case chainBreak = "chain_break"            // Battle pass tier unlock
    case magicSpark = "magic_spark"            // Reward claim sparkle

    // Atmospheric — Minigames
    case wheelSpin = "wheel_spin"          // Fortune wheel ratchet
    case shellShuffle = "shell_shuffle"    // Shell game shuffle
    case pickaxeHit = "pickaxe_hit"        // Gold mine tap

    // Atmospheric — Buildings / Hub
    case doorCreak = "door_creak"          // Building entry
    case torchIgnite = "torch_ignite"      // Screen transition fire whoosh

    // Misc
    case coinDrop = "coin_drop"
    case itemDrop = "item_drop"
    case potionUse = "potion_use"
    case chestOpen = "chest_open"
    case chestClose = "chest_close"
    case goldMine = "gold_mine"

    // Dice table (3D throw)
    case diceHit = "dice_hit"              // A die lands / knocks a die or the rim
    case diceShake = "dice_shake"          // Dice rattling in the hand
    case countDrum = "count_drum"          // One of a turn's last three seconds
    case turnOver = "turn_over"            // The turn's clock ran out
    case goblinSnort = "goblin_snort"      // The goblin on a broken guard die, tapped
    case ratSqueak = "rat_squeak"          // The tavern's rat, touched
    case focusEmpty = "focus_empty"        // Not enough Focus: two dull crystal knocks

    // The Deck of Fate (hero creation) — the scene fires its own haptics
    case dragonRoar = "dragon_roar"
    case dragonBreath = "dragon_breath"
    case dragonWings = "dragon_wings"

    // The title: He Who Remembers, touched (`TitleStage.roar`, scripts/sfx/titan_roar.py)
    case titanRoar = "titan_roar"

    // The hall of a live duel: He Who Remembers behind the wall (`LiveDuelHall`).
    // The prototype's own takes, levelled by scripts/live_hall/level_audio.py.
    case wallKnock = "wall_knock"          // Something pounds on the wall from the other side
    case wallSmash = "wall_smash"          // The wall bursts into the cellar
    case wallRoar = "wall_roar"            // He leans into the hole and roars
    case gateChaseRight = "gate_chase_right" // Hero select: the lamplighter and the beast run past
    case gateChaseLeft = "gate_chase_left"   // the same, its channels swapped (scripts/sfx/gate_chase.py)
    case wallSpit = "wall_spit"            // He chokes, and spits the rival onto his stone

    // Duel table — the blow itself and what it leaves on the board (2026-12-21)
    case swingWhoosh = "swing_whoosh"      // Weapon cutting air as the lunge starts
    case bodyThud = "body_thud"            // Meaty layer under a landed blow
    case woodSplinter = "wood_splinter"    // Board chips flying off on impact
    case teethClatter = "teeth_clatter"    // Knocked-out teeth bouncing on the table
    case boneCrunch = "bone_crunch"        // Crit to the jaw
    case debrisSettle = "debris_settle"    // Chips and teeth coming to rest
    case scorchSizzle = "scorch_sizzle"    // Fire blow burning the board
    case boltZap = "bolt_zap"              // Lightning blow searing the board
    case frostCrackle = "frost_crackle"    // Ice blow frosting the board
    case acidHiss = "acid_hiss"            // Poison blow eating into the board

    // Duel finale — the loser's card (`DuelFinaleOverlay`, scripts/sfx/finale_shatter.py)
    case finaleCrack = "finale_crack"      // Its seams open, up to the burst
    case finaleBurst = "finale_burst"      // It bursts and the pieces come down
    case victoryHorn = "victory_horn"      // The victory emblem, start to end (`VictoryEmblem`)
    case defeatKnell = "defeat_knell"      // The defeat emblem, the knell to the last nail (`DefeatEmblem`, scripts/sfx/defeat_knell.py)
    case crowdCheer = "crowd_cheer"        // The stands after a won duel
    case crowdBoo = "crowd_boo"            // …and after a lost one
    case standsCheer = "stands_cheer"      // The stands beside the table: a blow they liked
    case standsBoo = "stands_boo"          // …and one they did not
    case vegToss = "veg_toss"              // Greens leave a fist in the stands
    case vegSplat = "veg_splat"            // A tomato on a portrait
    case vegThud = "veg_thud"              // …a cabbage
    case vegBone = "veg_bone"              // …a bone

    // A new boss awakens (`BossAwakeningOverlay`, scripts/sfx/boss_awakening.py)
    case bossSealHit = "boss_seal_hit"     // It rams the seal, a chain snaps
    case bossSealBurst = "boss_seal_burst" // The wax, the oil, the fire going out
    case bossLand = "boss_land"            // It drops into the pit, the ground breaks

    var filename: String { rawValue + ".caf" }

    /// Number of available sound files for this SFX (1 = no variations).
    /// Variations are named `<rawValue>_2.caf`, `<rawValue>_3.caf`, etc.
    var variationCount: Int {
        switch self {
        case .hitPhysical:      return 7  // hit_physical + _2.._7
        case .hitMagical:       return 7  // hit_magical + _2.._7
        case .hitCritical:      return 6  // hit_critical + _2.._6
        case .hitPoison:        return 2  // hit_poison + _2, _3
        case .hitRogue:         return 4  // hit_rogue + _2.._4
        case .hitTrue:          return 4  // hit_true + _2.._4
        case .combatBlock:      return 4  // combat_block + _2.._4
        case .combatMiss:       return 4  // combat_miss + _2.._4
        case .combatDodge:      return 3  // combat_dodge + _2, _3
        case .combatPoison:     return 5  // combat_poison + _2.._6
        case .combatHeal:       return 2  // combat_heal + _2, _3
        case .combatSpecial:    return 2  // combat_special + _2
        case .combatShield:     return 4  // combat_shield + _2.._4
        case .uiEquip:          return 2  // ui_equip + _2
        case .uiUnequip:        return 2  // ui_unequip + _2
        case .chestOpen:        return 3  // chest_open + _2, _3
        case .chestClose:       return 2  // chest_close + _2
        case .goldMine:         return 5  // gold_mine + _2.._5
        case .dungeonEnter:     return 3  // dungeon_enter + _2, _3
        case .dungeonBossAppear: return 3  // dungeon_boss_appear + _2, _3
        case .dungeonDoorOpen:  return 2  // dungeon_door_open + _2
        case .dungeonDoorClose: return 2  // dungeon_door_close + _2
        case .thunderRumble:    return 3  // thunder_rumble + _2, _3
        case .rainAmbient:      return 1  // rain_ambient (continuous, no variations)
        case .crowdRoar:        return 2  // crowd_roar + _2
        case .warDrums:         return 2  // war_drums + _2
        case .coinsJingle:      return 3  // coins_jingle + _2, _3
        case .armorClink:       return 2  // armor_clink + _2
        case .creatureGrowl:    return 3  // creature_growl + _2, _3
        case .titanRoar:        return 2  // titan_roar + _2
        case .rockCrumble:      return 2  // rock_crumble + _2
        case .footstepStone:    return 4  // footstep_stone + _2.._4
        case .footstepWood:     return 3  // footstep_wood + _2, _3
        case .pickaxeHit:       return 3  // pickaxe_hit + _2, _3
        case .doorCreak:        return 2  // door_creak + _2
        case .diceHit:          return 4  // dice_hit + _2.._4
        case .diceShake:        return 3  // dice_shake + _2, _3
        case .goblinSnort:      return 2  // goblin_snort + _2
        case .ratSqueak:        return 3  // rat_squeak + _2, _3
        case .vegSplat:         return 2  // veg_splat + _2
        case .swingWhoosh:      return 2  // swing_whoosh + _2
        case .woodSplinter:     return 2  // wood_splinter + _2
        default:                return 1
        }
    }

    // MARK: - Gain

    /// Lift over the effects slider. The files are levelled against each
    /// other, but the battle track is mastered about as loud as a blow, and
    /// at equal sliders it buried them (Art, 2026-12-23). 1 = as is.
    var gain: Float {
        switch self {
        case .hitPhysical, .hitMagical, .hitCritical, .hitPoison, .hitRogue, .hitTrue,
             .combatBlock, .bodyThud, .woodSplinter, .boneCrunch:
            return 2.5
        case .titanRoar:
            return 4
        case .wallKnock, .wallSmash, .wallRoar, .wallSpit:
            return 2.5
        case .swingWhoosh:
            return 3
        case .combatMiss, .teethClatter, .debrisSettle, .scorchSizzle, .boltZap, .frostCrackle, .acidHiss,
             .diceHit, .vegSplat, .vegThud, .vegBone, .gateChaseRight, .gateChaseLeft:
            return 1.8
        default:
            return 1
        }
    }

    // MARK: - Haptic Mapping

    /// Returns the haptic feedback to fire alongside this SFX.
    /// `nil` = no haptic (scroll sounds, passive sounds).
    var haptic: (() -> Void)? {
        switch self {
        // UI — lightweight taps
        case .uiTap, .uiToggle, .uiSlide:
            return { HapticManager.light() }
        case .uiTapHeavy, .uiConfirm:
            return { HapticManager.medium() }
        case .uiOpen, .uiClose, .uiTransition, .uiBack:
            return { HapticManager.selection() }
        case .uiCancel:
            return { HapticManager.light() }
        case .uiError:
            return { HapticManager.error() }
        case .focusEmpty:
            return { HapticManager.warning() }
        case .countDrum, .goblinSnort:
            return { HapticManager.light() }
        case .turnOver:
            return { HapticManager.heavy() }

        // UI — special moments
        case .uiPurchase, .uiEquip, .uiUnequip:
            return { HapticManager.medium() }
        case .uiSell:
            return { HapticManager.light() }
        case .uiUpgradeSuccess:
            return { HapticManager.success() }
        case .uiUpgradeFail:
            return { HapticManager.warning() }
        case .uiLevelUp:
            return { HapticManager.success() }
        case .uiQuestComplete:
            return { HapticManager.stamp() }
        case .uiRewardClaim:
            return { HapticManager.medium() }

        // Battle result
        case .battleVictory:
            return { HapticManager.victory() }
        case .battleDefeat:
            return { HapticManager.defeat() }
        case .battleDraw:
            return { HapticManager.warning() }
        case .battleStart:
            return { HapticManager.heavy() }

        // Combat — hits
        case .hitPhysical:
            return { HapticManager.medium() }
        case .hitMagical:
            return { HapticManager.light() }
        case .hitCritical:
            return { HapticManager.heavy() }
        case .hitPoison:
            return { HapticManager.light() }
        case .hitRogue:
            return { HapticManager.medium() }
        case .hitTrue:
            return { HapticManager.medium() }

        // Combat — actions
        case .combatBlock:
            return { HapticManager.medium() }
        case .combatMiss, .combatDodge:
            return nil // No haptic for misses (feels wrong)
        case .combatPoison:
            return { HapticManager.light() }
        case .combatHeal:
            return { HapticManager.success() }
        case .combatDeath:
            return { HapticManager.shake() }
        case .combatSpecial:
            return { HapticManager.heavy() }
        case .combatShield:
            return { HapticManager.medium() }
        case .combatBuff:
            return { HapticManager.light() }

        // Dungeon
        case .dungeonEnter:
            return { HapticManager.heavy() }
        case .dungeonFloorComplete:
            return { HapticManager.success() }
        case .dungeonBossAppear:
            return { HapticManager.heavy() }
        case .dungeonDoorOpen, .dungeonDoorClose:
            return { HapticManager.medium() }
        case .dungeonGateClose:
            return { HapticManager.heavy() }
        case .dungeonUnlock:
            return { HapticManager.success() }

        // Ambient — weather
        // The stands of a duel: the blow and the jolt of the portrait are felt already
        case .standsCheer, .standsBoo, .vegToss, .vegBone:
            return nil
        case .vegSplat, .vegThud:
            return { HapticManager.light() }

        case .thunderRumble:
            return nil  // No haptic (ambient rumble)
        case .rainAmbient:
            return nil  // No haptic (continuous ambient)

        // Atmospheric — Arena
        case .crowdRoar:
            return { HapticManager.heavy() }
        case .warDrums:
            return { HapticManager.medium() }
        case .gongHit:
            return { HapticManager.heavy() }

        // Atmospheric — Shop & Economy
        case .coinsJingle:
            return { HapticManager.light() }
        case .merchantGreet:
            return { HapticManager.light() }
        case .pouchDrop:
            return { HapticManager.medium() }

        // Atmospheric — Inventory & Forge
        case .armorClink:
            return { HapticManager.medium() }
        case .clothRustle:
            return { HapticManager.light() }
        case .magicShimmer:
            return { HapticManager.light() }
        case .anvilStrike:
            return { HapticManager.heavy() }
        case .enchantGlow:
            return { HapticManager.success() }

        // Atmospheric — Dungeon
        case .creatureGrowl:
            return { HapticManager.heavy() }
        case .rockCrumble:
            return { HapticManager.heavy() }
        case .chainRattle:
            return { HapticManager.medium() }
        case .footstepStone, .footstepWood:
            return nil  // No haptic for footsteps (too frequent)

        // Atmospheric — Rewards & Ceremonies
        case .epicHornFanfare:
            return { HapticManager.victory() }
        case .sealStamp, .waxStamp, .stampSlam:
            return { HapticManager.stamp() }
        case .quillScratch:
            return nil
        case .scrollUnfurl:
            return { HapticManager.light() }
        case .chainBreak:
            return { HapticManager.heavy() }
        case .magicSpark:
            return { HapticManager.light() }

        // Atmospheric — Minigames
        case .wheelSpin:
            return nil  // No haptic (continuous sound)
        case .shellShuffle:
            return nil  // No haptic (continuous sound)
        case .pickaxeHit:
            return { HapticManager.medium() }

        // Atmospheric — Hub
        case .doorCreak:
            return { HapticManager.medium() }
        case .torchIgnite:
            return nil  // No haptic (ambient whoosh)

        // Misc
        case .coinDrop:
            return { HapticManager.light() }
        case .itemDrop:
            return { HapticManager.medium() }
        case .potionUse:
            return { HapticManager.light() }
        case .chestOpen:
            return { HapticManager.medium() }
        case .chestClose:
            return { HapticManager.light() }
        case .goldMine:
            return { HapticManager.medium() }

        // Dice table — DiceTableScene fires its own haptics by impact strength
        case .diceHit, .diceShake, .dragonRoar, .dragonBreath, .dragonWings, .titanRoar:
            return nil

        // The hall of a live duel — `LiveDuelHall` fires its own with each beat
        case .wallKnock, .wallSmash, .wallRoar, .wallSpit:
            return nil

        // The tavern's rat squeaks unasked too; a tap has its own haptic
        case .ratSqueak:
            return nil

        // Hero select: nobody touched anything
        case .gateChaseRight, .gateChaseLeft:
            return nil

        // Duel table layers — the hit sound under them already carries the haptic
        case .swingWhoosh, .bodyThud, .woodSplinter, .teethClatter, .boneCrunch,
             .debrisSettle, .scorchSizzle, .boltZap, .frostCrackle, .acidHiss,
             .finaleCrack, .finaleBurst, .victoryHorn, .defeatKnell, .crowdCheer, .crowdBoo:
            return nil

        // A boss awakens — `BossAwakeningOverlay` fires its own haptics
        case .bossSealHit, .bossSealBurst, .bossLand:
            return nil
        }
    }

    // MARK: - Combat Mapping

    /// Map a VFXEffectType to the corresponding SFX.
    static func from(vfxType: VFXEffectType) -> SFX {
        switch vfxType {
        case .physicalHit:  return .hitPhysical
        case .physicalCrit: return .hitCritical
        case .magicalHit:   return .hitMagical
        case .magicalCrit:  return .hitCritical
        case .poisonHit:    return .hitPoison
        case .poisonCrit:   return .hitCritical
        // No dedicated fire SFX asset yet — alias to magical until a burn/flame
        // wav lands in Resources/Audio/SFX/.
        case .fireHit:      return .hitMagical
        case .fireCrit:     return .hitCritical
        case .trueHit:      return .hitTrue
        case .trueCrit:     return .hitCritical
        case .dodge:        return .combatDodge
        case .miss:         return .combatMiss
        case .block:        return .combatBlock
        case .heal:         return .combatHeal
        case .statusProc:   return .combatPoison
        }
    }
}
