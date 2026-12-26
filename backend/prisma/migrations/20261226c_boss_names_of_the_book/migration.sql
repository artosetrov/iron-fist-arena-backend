-- 20261226c_boss_names_of_the_book
-- The last bosses take the names the Book gives them (approved 2026-12-25).
-- image_url stays: the pictures in the app keep the old names.
-- Any order with the deploy. Old names in open runs: none on 2026-12-26.
UPDATE "dungeon_bosses" b SET "name" = 'Magroth the Molten King', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'scorched_mines' AND b."name" = 'Pyrax the Molten King';
UPDATE "dungeon_bosses" b SET "name" = 'Mycora, the Overgrowth', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'fungal_grotto' AND b."name" = 'The Overgrowth';
UPDATE "dungeon_bosses" b SET "name" = 'Iskarn the Eternal', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'frozen_abyss' AND b."name" = 'Glacius the Eternal';
UPDATE "dungeon_bosses" b SET "name" = 'Gyrrax, the Grand Engine', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'clockwork_citadel' AND b."name" = 'The Grand Engine';
UPDATE "dungeon_bosses" b SET "name" = 'Lumenar, the Heart of the Ray', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'realm_of_light' AND b."name" = 'The Heart of the Ray';
UPDATE "dungeon_bosses" b SET "name" = 'Ulghara the Devourer', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'abyssal_depths' AND b."name" = 'Charybdis the Devourer';
UPDATE "dungeon_bosses" b SET "name" = 'Nyxul, the Whispering Dark', "updated_at" = now()
  FROM "dungeons" d WHERE b."dungeon_id" = d."id" AND d."slug" = 'shadow_realm' AND b."name" = 'The Whispering Dark';
