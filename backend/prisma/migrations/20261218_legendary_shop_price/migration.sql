-- =============================================================================
-- 20261218_legendary_shop_price
--
-- Legendary gear in the shop costs 12x its sell price (was 4x): 7,500-32,000
-- gold becomes 22,500-96,000. The shop charges items.buy_price, so this row
-- update IS the price change.
--
-- Why: on the catalog simulator (npm run sim:progression) a full-stamina
-- player bought all twelve legendary slots by day 30, four days after the
-- level cap, with one item drop every ten days. At 12x the set takes until
-- day 55 and a legendary drop is worth about a week of income.
--
-- Idempotent: the price is derived from sell_price, so a second run changes
-- nothing. Run against prod via Supabase MCP when the backend deploys.
-- =============================================================================

UPDATE "items"
SET "buy_price" = "sell_price" * 12
WHERE "rarity" = 'legendary'
  AND "item_type" <> 'consumable'
  AND "sell_price" > 0
  AND "buy_price" <> "sell_price" * 12;
