-- 20261229b_items_without_the_church
-- The Church of the Last Blow is gone from the world (Art, 2026-12-29); what it
-- kept belongs to the king and his court. Data only: six card lines and two names.
-- Every statement checks the old text, so it is safe to run twice and leaves alone
-- a row somebody has edited since. Order does not matter for the app: the story
-- and the Russian line come from item-lore.json with the backend.

-- 1. The line a card always shows (items.description).
UPDATE "items" SET "description" = 'Well linen. The king says the blue is grace.', "updated_at" = NOW() WHERE "catalog_id" = 'chest_spiritweave' AND "description" = 'Communion linen. The Church says the blue is grace.';
UPDATE "items" SET "description" = 'Court work. The thorns point inward. That is the king''s truth.', "updated_at" = NOW() WHERE "catalog_id" = 'helm_crown_of_thorns' AND "description" = 'Church work. The thorns point inward. That is the doctrine.';
UPDATE "items" SET "description" = 'The king calls it a miracle. It has happened four times.', "updated_at" = NOW() WHERE "catalog_id" = 'amu_phoenix_heart' AND "description" = 'The Church calls it a miracle. It has happened four times.';
UPDATE "items" SET "description" = 'The herald says it killed the Remembering. He was not killed.', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_dawnbreaker' AND "description" = 'The Church says the god was killed with it. He was not killed.';
UPDATE "items" SET "description" = 'The king''s own plate. He wore it down to relieve the foreman.', "updated_at" = NOW() WHERE "catalog_id" = 'chest_godplate' AND "description" = 'The Church blessed it. He wore it down to relieve the foreman.';
UPDATE "items" SET "description" = 'The king calls these the ashes of the Remembering. Bought by weight.', "updated_at" = NOW() WHERE "catalog_id" = 'relic_crown_of_ashes' AND "description" = 'The Church says these are the god''s ashes. It bought them by weight.';

-- 2. Names.
UPDATE "items" SET "item_name" = 'The Herald''s Proof', "updated_at" = NOW() WHERE "catalog_id" = 'wpn_dawnbreaker' AND "item_name" = 'The Bishop''s Proof';
UPDATE "items" SET "item_name" = 'Kingplate Armor', "updated_at" = NOW() WHERE "catalog_id" = 'chest_godplate' AND "item_name" = 'Godplate Armor';
