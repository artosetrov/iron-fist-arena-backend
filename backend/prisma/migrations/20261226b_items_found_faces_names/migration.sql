-- 20261226b_items_found_faces_names (generated: scripts/generate-items-world-migration.ts)
-- Order does not matter for the app; run it after the backend is live, because
-- the pictures of image_url are served by it (backend/public/items).

-- 1. What an account has ever held.
CREATE TABLE IF NOT EXISTS "item_discoveries" (
  "user_id"    TEXT NOT NULL,
  "catalog_id" TEXT NOT NULL,
  "found_at"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "item_discoveries_pkey" PRIMARY KEY ("user_id", "catalog_id")
);
DO $$ BEGIN
  ALTER TABLE "item_discoveries"
    ADD CONSTRAINT "item_discoveries_user_id_fkey"
    FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
ALTER TABLE "item_discoveries" ENABLE ROW LEVEL SECURITY;

-- 2. Their own pictures. An app without them downloads image_url.
UPDATE "items" SET "image_key" = "catalog_id",
  "image_url" = 'https://api.hexboundapp.com/items/' || "catalog_id" || '.png', "updated_at" = NOW()
WHERE "catalog_id" IN (
  'fallen_practice_wraps',
  'fallen_gnawed_signet',
  'fallen_tongmasters_mitts',
  'fallen_sporeproof_mask',
  'fallen_capsplitter',
  'fallen_twin_knot',
  'fallen_toadproof_greaves',
  'fallen_bandage_of_the_grove',
  'fallen_stewmasters_ladle',
  'fallen_three_collars',
  'fallen_listening_stone',
  'fallen_barkhide_mantle',
  'fallen_canary_charm',
  'fallen_slagproof_boots',
  'fallen_shift_whistle',
  'fallen_carapace_buckler',
  'fallen_stokers_gauntlets',
  'fallen_whelphide_jerkin',
  'fallen_glassbreaker',
  'fallen_last_waltz',
  'fallen_pressure_girdle',
  'fallen_lamplighters_ring',
  'fallen_packfrost_boots',
  'fallen_trollgrip',
  'fallen_sentinels_visor',
  'fallen_crows_nest_glass',
  'fallen_facet_ward',
  'fallen_rimescale_mail',
  'fallen_ninth_candle',
  'fallen_tuskbreaker',
  'fallen_loose_screw',
  'fallen_winding_key',
  'fallen_piston_fists',
  'fallen_dancing_shoes',
  'fallen_grounding_chain',
  'fallen_boilerplate',
  'fallen_clockwork_wingblade',
  'fallen_rejection_stamp',
  'fallen_gatehouse_greaves',
  'fallen_candlecap',
  'fallen_returned_arrow',
  'fallen_tamers_collar',
  'fallen_ashen_beads',
  'fallen_gilded_grips',
  'fallen_sixth_feather',
  'fallen_prismscale_leggings',
  'fallen_shroud_of_thin_light',
  'fallen_noonhammer',
  'fallen_nightlight',
  'fallen_softstep_boots',
  'fallen_lightless_gloves',
  'fallen_your_own_helm',
  'fallen_sunless_fang',
  'fallen_unlit_grimoire',
  'fallen_chain_of_seven_fears',
  'fallen_oblivion_mail',
  'fallen_nothings_stride',
  'fallen_thousand_bite_boots',
  'fallen_two_lead_leash',
  'fallen_burnt_favour',
  'fallen_hellforged_grips',
  'fallen_traitors_banner_spear',
  'fallen_empty_reliquary',
  'fallen_scorchscale_plate',
  'fallen_fallen_halo',
  'fallen_last_door_key'
);

-- 3. Names of our own.
UPDATE "items" SET "item_name" = 'Six Signatures', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_excalibur' AND "item_name" = 'Excalibur';
UPDATE "items" SET "item_name" = 'Bell''s Edge', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_stormbringer' AND "item_name" = 'Stormbringer';
UPDATE "items" SET "item_name" = 'The Late Sword', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_soulreaver' AND "item_name" = 'Soulreaver';
UPDATE "items" SET "item_name" = 'The Missing Point', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_worldbreaker' AND "item_name" = 'Worldbreaker';
UPDATE "items" SET "item_name" = 'The Bishop''s Proof', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_dawnbreaker' AND "item_name" = 'Dawnbreaker';
