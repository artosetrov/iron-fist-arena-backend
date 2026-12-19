-- =============================================================================
-- 20261219_avatar_grid_beastfolk
--
-- Hero avatars on one grid, Beastfolk, and 40 new paid skins
-- (docs/08_prompts/PREMIUM_AVATARS_PROMPTS.md, "Avatar grid").
--
-- 1. Ten dog skins are redrawn as other beasts under new keys. Slot, rarity, price
--    and sort order stay. Owners and wearers move with the rename
--    (cosmetics.ref_id, characters.avatar).
-- 2. Forty new paid skins, one per class for every origin and gender, sort 13-16
--    (warrior, rogue, mage, tank): uncommon 2500 gold, rare 8000 gold, epic 400 gems,
--    legendary 800 gems. Images ship in the iOS bundle
--    (Assets.xcassets/PremiumAvatars/<skin_key>.imageset), so image_url is NULL and
--    image_key = skin_key.
-- 3. The seeded arena bots (users.auth_provider = 'bot') still wear pre-skin avatar
--    keys (warlord, barbarian, sorceress, huntress) that match no skin, so the app
--    falls back to its 16-portrait pool. Each gets a bundled skin of its origin,
--    gender and class, picked by a hash of the character id, from the arena bot
--    roster's skins (backend/src/lib/game/bot-roster.ts, slots 5-12) without the
--    ten redrawn dog skins, so every live app build has the art.
--
-- Apply together with the app release that bundles the new images. Older builds
-- don't carry the 50 new keys and show a fallback portrait for them.
-- Idempotent: re-running changes nothing.
-- =============================================================================

-- 1. Dog skins -> beasts ---------------------------------------------------------
CREATE TEMP TABLE _skin_renames (old_key text PRIMARY KEY, new_key text NOT NULL, new_name text NOT NULL);
INSERT INTO _skin_renames (old_key, new_key, new_name) VALUES
  ('dogfolk_f_boxer', 'dogfolk_f_lioness', 'Lioness'),
  ('dogfolk_f_bastion_matriarch', 'dogfolk_f_ursa_matriarch', 'Ursa Matriarch'),
  ('dogfolk_f_poodle_enchantress', 'dogfolk_f_owl_seer', 'Owl Seer'),
  ('dogfolk_f_shepherd_guard', 'dogfolk_f_tortoise_warden', 'Tortoise Warden'),
  ('dogfolk_m_bulldog', 'dogfolk_m_bull_brute', 'Bull Brute'),
  ('dogfolk_m_jackal', 'dogfolk_m_rat_cutpurse', 'Rat Cutpurse'),
  ('dogfolk_m_shadow_hound', 'dogfolk_m_panther_shade', 'Panther Shade'),
  ('dogfolk_m_beagle_scholar', 'dogfolk_m_toad_shaman', 'Toad Shaman'),
  ('dogfolk_m_mastiff', 'dogfolk_m_boar_bulwark', 'Boar Bulwark'),
  ('dogfolk_m_iron_saint', 'dogfolk_m_croc_warlord', 'Croc Warlord');

UPDATE "appearance_skins" s
   SET "skin_key" = r.new_key, "name" = r.new_name, "image_key" = r.new_key, "updated_at" = NOW()
  FROM _skin_renames r
 WHERE s."skin_key" = r.old_key
   AND NOT EXISTS (SELECT 1 FROM "appearance_skins" x WHERE x."skin_key" = r.new_key);

UPDATE "cosmetics" c
   SET "ref_id" = r.new_key
  FROM _skin_renames r
 WHERE c."type" = 'skin' AND c."ref_id" = r.old_key;

UPDATE "characters" ch
   SET "avatar" = r.new_key
  FROM _skin_renames r
 WHERE ch."avatar" = r.old_key;

DROP TABLE _skin_renames;

-- 2. Forty new paid skins -------------------------------------------------------
INSERT INTO "appearance_skins"
  ("id", "skin_key", "name", "origin", "gender", "rarity",
   "price_gold", "price_gems", "image_url", "image_key", "is_default",
   "sort_order", "created_at", "updated_at")
SELECT gen_random_uuid()::text, v.skin_key, v.name, v.origin::"CharacterOrigin", v.gender::"CharacterGender",
       v.rarity, v.price_gold, v.price_gems, NULL, v.skin_key, false, v.sort_order, NOW(), NOW()
  FROM (VALUES
  ('human_m_pit_champion', 'Pit Champion', 'human', 'male', 'rare', 8000, 0, 13),
  ('human_m_highwayman', 'Highwayman', 'human', 'male', 'uncommon', 2500, 0, 14),
  ('human_m_storm_magus', 'Storm Magus', 'human', 'male', 'legendary', 0, 800, 15),
  ('human_m_gate_warden', 'Gate Warden', 'human', 'male', 'epic', 0, 400, 16),
  ('human_f_blade_dancer', 'Blade Dancer', 'human', 'female', 'epic', 0, 400, 13),
  ('human_f_velvet_mask', 'Velvet Mask', 'human', 'female', 'legendary', 0, 800, 14),
  ('human_f_herbalist', 'Herbalist', 'human', 'female', 'uncommon', 2500, 0, 15),
  ('human_f_bell_warden', 'Bell Warden', 'human', 'female', 'rare', 8000, 0, 16),
  ('orc_m_gutripper', 'Gutripper', 'orc', 'male', 'uncommon', 2500, 0, 13),
  ('orc_m_trapper', 'Trapper', 'orc', 'male', 'rare', 8000, 0, 14),
  ('orc_m_spore_shaman', 'Spore Shaman', 'orc', 'male', 'epic', 0, 400, 15),
  ('orc_m_iron_khan', 'Iron Khan', 'orc', 'male', 'legendary', 0, 800, 16),
  ('orc_f_tusk_reaver', 'Tusk Reaver', 'orc', 'female', 'rare', 8000, 0, 13),
  ('orc_f_shadow_tusk', 'Shadow Tusk', 'orc', 'female', 'epic', 0, 400, 14),
  ('orc_f_storm_mother', 'Storm Mother', 'orc', 'female', 'legendary', 0, 800, 15),
  ('orc_f_cauldron_guard', 'Cauldron Guard', 'orc', 'female', 'uncommon', 2500, 0, 16),
  ('skeleton_m_dread_champion', 'Dread Champion', 'skeleton', 'male', 'legendary', 0, 800, 13),
  ('skeleton_m_gravedigger', 'Gravedigger', 'skeleton', 'male', 'uncommon', 2500, 0, 14),
  ('skeleton_m_bone_alchemist', 'Bone Alchemist', 'skeleton', 'male', 'rare', 8000, 0, 15),
  ('skeleton_m_barrow_knight', 'Barrow Knight', 'skeleton', 'male', 'epic', 0, 400, 16),
  ('skeleton_f_bone_reaver', 'Bone Reaver', 'skeleton', 'female', 'uncommon', 2500, 0, 13),
  ('skeleton_f_masquerade', 'Masquerade', 'skeleton', 'female', 'epic', 0, 400, 14),
  ('skeleton_f_candle_witch', 'Candle Witch', 'skeleton', 'female', 'rare', 8000, 0, 15),
  ('skeleton_f_ossuary_saint', 'Ossuary Saint', 'skeleton', 'female', 'legendary', 0, 800, 16),
  ('demon_m_chain_reaver', 'Chain Reaver', 'demon', 'male', 'rare', 8000, 0, 13),
  ('demon_m_soul_broker', 'Soul Broker', 'demon', 'male', 'legendary', 0, 800, 14),
  ('demon_m_ember_acolyte', 'Ember Acolyte', 'demon', 'male', 'uncommon', 2500, 0, 15),
  ('demon_m_furnace_guard', 'Furnace Guard', 'demon', 'male', 'epic', 0, 400, 16),
  ('demon_f_ashen_valkyrie', 'Ashen Valkyrie', 'demon', 'female', 'legendary', 0, 800, 13),
  ('demon_f_cutthroat', 'Cutthroat', 'demon', 'female', 'uncommon', 2500, 0, 14),
  ('demon_f_blood_oracle', 'Blood Oracle', 'demon', 'female', 'epic', 0, 400, 15),
  ('demon_f_brass_bulwark', 'Brass Bulwark', 'demon', 'female', 'rare', 8000, 0, 16),
  ('dogfolk_m_bear_berserker', 'Bear Berserker', 'dogfolk', 'male', 'legendary', 0, 800, 13),
  ('dogfolk_m_raccoon_bandit', 'Raccoon Bandit', 'dogfolk', 'male', 'uncommon', 2500, 0, 14),
  ('dogfolk_m_ram_druid', 'Ram Druid', 'dogfolk', 'male', 'rare', 8000, 0, 15),
  ('dogfolk_m_rhino_guard', 'Rhino Guard', 'dogfolk', 'male', 'epic', 0, 400, 16),
  ('dogfolk_f_croc_huntress', 'Croc Huntress', 'dogfolk', 'female', 'rare', 8000, 0, 13),
  ('dogfolk_f_tigress_blade', 'Tigress Blade', 'dogfolk', 'female', 'legendary', 0, 800, 14),
  ('dogfolk_f_hare_witch', 'Hare Witch', 'dogfolk', 'female', 'uncommon', 2500, 0, 15),
  ('dogfolk_f_badger_shieldmaiden', 'Badger Shieldmaiden', 'dogfolk', 'female', 'epic', 0, 400, 16)
  ) AS v(skin_key, name, origin, gender, rarity, price_gold, price_gems, sort_order)
 WHERE NOT EXISTS (SELECT 1 FROM "appearance_skins" s WHERE s."skin_key" = v.skin_key);

-- 3. Seeded bots: legacy avatar keys -> a bundled skin of their class ----------
CREATE TEMP TABLE _bot_skins (origin text NOT NULL, gender text NOT NULL, class text NOT NULL, skin_key text NOT NULL);
INSERT INTO _bot_skins (origin, gender, class, skin_key) VALUES
  ('human', 'male', 'warrior', 'human_m_sellsword'),
  ('human', 'male', 'warrior', 'human_m_crusader'),
  ('human', 'male', 'rogue', 'human_m_cutpurse'),
  ('human', 'male', 'rogue', 'human_m_nightblade'),
  ('human', 'male', 'mage', 'human_m_alchemist'),
  ('human', 'male', 'mage', 'human_m_archmage'),
  ('human', 'male', 'tank', 'human_m_shieldbearer'),
  ('human', 'male', 'tank', 'human_m_bastion_lord'),
  ('human', 'female', 'warrior', 'human_f_shieldmaiden'),
  ('human', 'female', 'warrior', 'human_f_valkyrie'),
  ('human', 'female', 'rogue', 'human_f_duelist'),
  ('human', 'female', 'rogue', 'human_f_shadow_queen'),
  ('human', 'female', 'mage', 'human_f_hedge_witch'),
  ('human', 'female', 'mage', 'human_f_star_oracle'),
  ('human', 'female', 'tank', 'human_f_iron_matron'),
  ('human', 'female', 'tank', 'human_f_templar_saint'),
  ('orc', 'male', 'warrior', 'orc_m_ironjaw'),
  ('orc', 'male', 'warrior', 'orc_m_bloodlord'),
  ('orc', 'male', 'rogue', 'orc_m_sneak'),
  ('orc', 'male', 'rogue', 'orc_m_venomfang'),
  ('orc', 'male', 'mage', 'orc_m_fire_shaman'),
  ('orc', 'male', 'mage', 'orc_m_storm_seer'),
  ('orc', 'male', 'tank', 'orc_m_boulder'),
  ('orc', 'male', 'tank', 'orc_m_warwall'),
  ('orc', 'female', 'warrior', 'orc_f_axe_mother'),
  ('orc', 'female', 'warrior', 'orc_f_war_queen'),
  ('orc', 'female', 'rogue', 'orc_f_scout'),
  ('orc', 'female', 'rogue', 'orc_f_widowmaker'),
  ('orc', 'female', 'mage', 'orc_f_bone_caller'),
  ('orc', 'female', 'mage', 'orc_f_blood_witch'),
  ('orc', 'female', 'tank', 'orc_f_ironhide'),
  ('orc', 'female', 'tank', 'orc_f_stone_mother'),
  ('skeleton', 'male', 'warrior', 'skeleton_m_grave_knight'),
  ('skeleton', 'male', 'warrior', 'skeleton_m_bone_king'),
  ('skeleton', 'male', 'rogue', 'skeleton_m_grinner'),
  ('skeleton', 'male', 'rogue', 'skeleton_m_phantom_blade'),
  ('skeleton', 'male', 'mage', 'skeleton_m_necromancer'),
  ('skeleton', 'male', 'mage', 'skeleton_m_soul_lich'),
  ('skeleton', 'male', 'tank', 'skeleton_m_tombguard'),
  ('skeleton', 'male', 'tank', 'skeleton_m_dread_bulwark'),
  ('skeleton', 'female', 'warrior', 'skeleton_f_bone_valkyrie'),
  ('skeleton', 'female', 'warrior', 'skeleton_f_death_duchess'),
  ('skeleton', 'female', 'rogue', 'skeleton_f_ghostthief'),
  ('skeleton', 'female', 'rogue', 'skeleton_f_widow_wraith'),
  ('skeleton', 'female', 'mage', 'skeleton_f_grave_witch'),
  ('skeleton', 'female', 'mage', 'skeleton_f_lich_queen'),
  ('skeleton', 'female', 'tank', 'skeleton_f_crypt_warden'),
  ('skeleton', 'female', 'tank', 'skeleton_f_iron_maiden'),
  ('demon', 'male', 'warrior', 'demon_m_pit_brawler'),
  ('demon', 'male', 'warrior', 'demon_m_hellknight'),
  ('demon', 'male', 'rogue', 'demon_m_imp_thief'),
  ('demon', 'male', 'rogue', 'demon_m_shadow_fiend'),
  ('demon', 'male', 'mage', 'demon_m_hexer'),
  ('demon', 'male', 'mage', 'demon_m_inferno_lord'),
  ('demon', 'male', 'tank', 'demon_m_brimstone_brute'),
  ('demon', 'male', 'tank', 'demon_m_abyss_warden'),
  ('demon', 'female', 'warrior', 'demon_f_fury'),
  ('demon', 'female', 'warrior', 'demon_f_hellblade_queen'),
  ('demon', 'female', 'rogue', 'demon_f_trickster'),
  ('demon', 'female', 'rogue', 'demon_f_night_temptress'),
  ('demon', 'female', 'mage', 'demon_f_cinder_witch'),
  ('demon', 'female', 'mage', 'demon_f_hellfire_empress'),
  ('demon', 'female', 'tank', 'demon_f_brimstone_matron'),
  ('demon', 'female', 'tank', 'demon_f_obsidian_aegis'),
  ('dogfolk', 'male', 'warrior', 'dogfolk_m_wolf_lord'),
  ('dogfolk', 'male', 'mage', 'dogfolk_m_moon_seer'),
  ('dogfolk', 'female', 'warrior', 'dogfolk_f_silver_alpha'),
  ('dogfolk', 'female', 'rogue', 'dogfolk_f_fox_thief'),
  ('dogfolk', 'female', 'rogue', 'dogfolk_f_night_huntress'),
  ('dogfolk', 'female', 'mage', 'dogfolk_f_spirit_fox');

WITH legacy AS (
  SELECT ch."id", ch."origin"::text AS origin, ch."gender"::text AS gender, ch."class"::text AS class
    FROM "characters" ch
    JOIN "users" u ON u."id" = ch."user_id"
   WHERE u."auth_provider" = 'bot'
     AND ch."avatar" NOT IN (SELECT "skin_key" FROM "appearance_skins")
),
options AS (
  -- the class's skins; a class with none (some Beastfolk) takes any skin of the origin and gender
  SELECT l."id", b.skin_key,
         row_number() OVER (PARTITION BY l."id" ORDER BY b.skin_key) - 1 AS i,
         count(*) OVER (PARTITION BY l."id") AS n
    FROM legacy l
    JOIN _bot_skins b ON b.origin = l.origin AND b.gender = l.gender
     AND (b.class = l.class
          OR NOT EXISTS (SELECT 1 FROM _bot_skins x
                          WHERE x.origin = l.origin AND x.gender = l.gender AND x.class = l.class))
)
UPDATE "characters" ch
   SET "avatar" = o.skin_key
  FROM options o
 WHERE o."id" = ch."id"
   AND o.i = (hashtext(ch."id")::bigint & 2147483647) % o.n;

DROP TABLE _bot_skins;
