# Hexbound Backend — TypeScript Rules

> Parent rules: see root `CLAUDE.md` for architecture, enums, tokens, deploy, git, Prisma sync.

## TypeScript & Next.js (CRITICAL)

- **`get*Config()` in `live-config.ts` are async.** Always `await`. Missing `await` = `Promise<number>` instead of `number`.
- **`runCombat()` is async.** Always `await runCombat(attacker, defender)`.
- **`calculateCurrentStamina()` takes 3 args:** `(currentStamina, maxStamina, lastUpdate)`. No 4th arg.
- **`StaminaResult`:** `{ stamina: number; updated: boolean }`. Use `.stamina`, NOT `.current`.
- **`CombatResult` fields:** `{ winnerId, loserId, turns, totalTurns, finalHp }`. No `.log`, `.duration`, `.player1FinalHp`.
- **`gems` on `User`, NOT `Character`.** Gold on Character, gems on User.
- **`Item` is a catalog model** — no `characterId`. Player items are in `EquipmentInventory`.
- **`DailyQuest`:** uses `day` (String "YYYY-MM-DD"), NOT `assignedDate`. Has `completed` but NO `claimed`.
- **`PvpMatch`:** `player1Id`/`player2Id`, NOT `attackerId`/`defenderId`. Field `playedAt`, not `createdAt`.
- **Next.js 15 `params` is `Promise`:** `const { id } = await params`. No direct destructuring.
- **Prisma `Json` double cast:** `as unknown as OfferContent[]`. For `InputJsonValue`: `(val ?? Prisma.JsonNull) as unknown as Prisma.InputJsonValue`.
- **`ignoreBuildErrors` is REMOVED.** TS errors block Vercel deploy. Fix properly.
- **`prisma generate` before `tsc`/`next build`.** Locally: `cd backend && npx prisma generate`.
- **No files with spaces or " 2" in name.** Delete macOS duplicates.
- **Game lib signatures:** `applyLevelUp(prisma, charId)`, `updateDailyQuestProgress(prisma, charId, questType, increment)`, `degradeEquipment(prisma, charId)`, `getKFactor(calibrationGames)` (async). When unsure, copy from `pvp/match/complete/route.ts`.
- **Character deletion:** PvpMatch FKs have no cascade. Nullify winnerId/loserId, deleteMany matches, THEN delete character.

## Admin Panel

- **Strict null checks:** Narrow `T | null` before use. `if (!x) throw` + assertion.
- **Build before push:** `npx next build` locally or check Vercel preview.

## Economy Rules SSoT (CRITICAL)

**Before changing ANY number in `balance.ts`**, read the economy constitution:

- `docs/06_game_systems/ECONOMY_RULES.md` — 20 rules (R1–R20) that every balance change must satisfy.
- `docs/06_game_systems/BALANCE_CONSTANTS.md` — curated narrative of current numbers + Economy v3 deltas.
- `docs/06_game_systems/ECONOMY_AUDIT_2026-04-13.md` — diagnosis that produced v3.
- `docs/06_game_systems/PREMIUM_PASS_MIGRATION.md` — ADR for `premium_forever` → Premium Pass (StoreKit subscription) migration.

**IAP catalog (`IAP_PRODUCTS` in `balance.ts`) owns an `enabled?: boolean` flag.** Products with `enabled === false` are still honored on server (for grandfathered owners / refund flows) but MUST be filtered out of `/api/iap/products` and rejected by `/api/iap/verify-receipt` with `"This product is no longer available for purchase"`.

**Never add a new SKU or change a price without touching:**
1. `IAP_PRODUCTS` in `balance.ts` (authoritative)
2. `BALANCE_CONSTANTS.md` table
3. Apple Connect StoreKit config (`product_id` must round-trip through `/verify-receipt` mapping at line ~55)
4. An ADR note if it's a monetization model change (subscription ↔ one-time, flat ↔ bundle)

## Economy & Purchase Routes (CRITICAL — TOCTOU)

**All purchase routes MUST validate limits INSIDE a Prisma `$transaction` with `SELECT FOR UPDATE` row lock.**

Bad: check limit → start transaction → execute. Good: start transaction → lock row → check limit → execute.

Pattern: `$transaction(async (tx) => { ... })` with `Serializable` isolation.

Applies to: shop offers, consumables, PvP stamina, minigame bets, any resource limit check.

## Wallet Ledger (CRITICAL)

**Every `user.update` that moves `gold` or `gems` carries `...walletNote('<reason>', characterId)`** (`src/lib/wallet-ledger.ts`); `grantRewardEntries` takes `reason`. A database trigger writes the `wallet_ledger` row, bots excluded; without a note the reason is `'unknown'`. A new reason also gets its Russian name in `admin/src/lib/wallet-reasons.ts`. `tests/lib/wallet-ledger.test.ts` guards all of this. Never write to `wallet_ledger` from code (the guest-to-account merge, which moves its rows, is the one exception), and never move the wallet with raw SQL.

## Inside an Interactive Transaction: tx Queries Only (CRITICAL)

Inside `prisma.$transaction(async (tx) => …)` never call anything that reads through the global `prisma` client — `getGameConfig*`, `get*Config()`, `calculateItemPowerScore`, cache-backed helpers. On a cold cache those reads queue for a pool connection while the transaction holds one, the transaction outlives its timeout and the next `tx` query fails with **P2028 "Transaction not found"**.

Load config before opening the transaction and pass it in. For item power use `loadItemPowerContext()` outside + `itemPowerScoreWith(ctx, …)` inside (`rollAndPersistLoot`). `previewLootDrop` also rolls rarity, so it takes `loadLootRollContext()` (power + drop tuning + rarity distribution) — the Descent act route and Fortune's Table `settleRound` load it before the transaction. Post-commit side effects in a route must not turn a committed result into a 500 — catch, log, answer with what was committed (see `/pvp/match/complete`).

## Atomic Increments (CRITICAL)

**All counter increments MUST use atomic SQL**, not read-then-write.

Bad: `findFirst` → read progress → `update(progress + 1)` (concurrent calls read same value).
Good: `$executeRawUnsafe('UPDATE ... SET progress = LEAST(progress + $1, target) WHERE ...')`.

Reference: `backend/src/lib/game/daily-quests.ts`.

## N+1 Prevention (CRITICAL)

**Never call DB queries or config lookups inside loops.**

- Config: load all into Map BEFORE loop, use sync lookup inside.
- Records: `findMany({ where: { id: { in: ids } } })` + Map, NOT `Promise.all(ids.map(findUnique))`.

## Rate Limiting (CRITICAL)

**All unauthenticated GET routes MUST have IP-based rate limiting.**

Pattern: `const ip = req.headers.get('x-forwarded-for')?.split(',')[0] || 'unknown'; await rateLimit('route:' + ip, limit, windowMs);`

Limits: leaderboard 30/min, search 20/min, profile 60/min. Utility: `src/lib/rate-limit.ts`.

**`src/middleware.ts` is not on the path of a signed-in request.** Its matcher takes `/api/dev/*` and requests with no `Authorization` header; a request with a token goes straight to its route. Do not widen it: a fresh middleware copy cost every tap 50–150 ms (`docs/10_operations/PERFORMANCE.md`). A rule for all of `/api` is a routing rule in `next.config.ts` (CORS: `src/lib/cors.ts`) or the route's own check.

## Minigame Daily Limits (CRITICAL)

**All minigames MUST have server-enforced daily limits.** Client-only limits are bypassable.

Count via `prisma.minigameSession.count({ where: { characterId, gameType, createdAt: { gte: todayStart } } })`.

Shell Game 20/day, Fortune Wheel 10/day, Gold Mine per slot schedule.

## API Error Handling (CRITICAL)

**Every route handler MUST wrap body in try/catch.** Unhandled errors expose stack traces.

Pattern: `try { ... } catch (error) { console.error('context:', error); return NextResponse.json({message: 'Internal error'}, {status: 500}); }`

Log: error message, stacktrace, request context. **Never log:** email, password, tokens, API keys, PII.

## Prisma Migrate Resolve Gotcha

`prisma migrate resolve --applied` marks migration as done **WITHOUT executing SQL**. Only use when SQL was already applied manually.

After any migration, verify tables exist:
```sql
SELECT column_name FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'characters';
```

## Dead Code Cleanup

After large refactors:
1. Grep for imports of old names across entire codebase
2. Delete files + remove references
3. Verify build succeeds
