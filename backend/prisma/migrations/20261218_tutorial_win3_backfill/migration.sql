-- =============================================================================
-- 20261218_tutorial_win3_backfill
--
-- The tutorial step "win 3 arena fights" (quest_id win_3_pvp) was advanced
-- only by /api/pvp/resolve. Dice PvP, the live mode, completes through
-- /api/pvp/match/complete, which never touched it: heroes with 7 wins sat at
-- 0/3 and the tutorial chain stopped there. The routes are fixed in the same
-- commit; this credits the wins already won.
--
-- Idempotent: it only raises progress toward pvp_wins on rows that are not
-- completed, so a second run changes nothing. Rewards are still claimed by the
-- player. Run against prod via Supabase MCP when the backend deploys.
-- =============================================================================

UPDATE "tutorial_quests" t
SET "progress" = LEAST(c."pvp_wins", t."target"),
    "is_completed" = LEAST(c."pvp_wins", t."target") >= t."target",
    "completed_at" = CASE
      WHEN LEAST(c."pvp_wins", t."target") >= t."target" AND t."completed_at" IS NULL THEN NOW()
      ELSE t."completed_at"
    END
FROM "characters" c
WHERE c."id" = t."character_id"
  AND t."quest_id" = 'win_3_pvp'
  AND t."is_completed" = false
  AND t."progress" < LEAST(c."pvp_wins", t."target");
