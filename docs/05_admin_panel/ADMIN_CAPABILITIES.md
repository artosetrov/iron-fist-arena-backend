# Admin Capabilities

*Updated: 2026-12-28 (Admin 2.0)*

The panel at `admin.hexboundapp.com`. UI language is Russian. The section map lives in
`admin/src/lib/sections.ts`: the sidebar, the second-level tabs and the search all read it.

## Sections

| Section | Pages | What it does |
|---|---|---|
| Город | `/` | Hub map with 30-day visitors per building, today's pulse, a live to-do list |
| Игроки | `/players`, `/social`, `/support`, `/moderation`, `/referrals` | Search, player card, reward by letter, ban, letters to support (answered in the game or by email), reports |
| Путь новичка | `/journey`, `/analytics` | Funnel, D1/D7/D30, screens, raw events |
| Где застревают | `/stuck` | What a player did in the 10 minutes after a lost fight, bosses heroes lose to twice, energy-outs and price looks against payments, the last screen of those who went silent. `?who=own` reads our own accounts |
| Лента игрока | `/trail?id=` | One account, newest first: events, every wallet move, every fight with how it stood at the end. Linked from the player card |
| Баланс | `/balance`, `/item-balance`, `/config`, `/snapshots` | Draft → compare → publish → revert; item power; raw keys; full snapshots |
| Экономика | `/economy`, `/consumables` | Gold and gems held; where they come from and go to, by reason and hero level (`wallet_ledger`); item prices, potions |
| Бои | `/fights`, `/matches`, `/matchmaking`, `/dungeons`, `/dungeon-map` | Classes, ranks, dungeons |
| Вещи и руны | `/items`, `/runes`, `/passives`, `/achievements`, `/looks`, `/appearances`, `/assets` | Content; runes, halls and frames are read-only (they live in code) |
| Сезон и задания | `/live`, `/seasons`, `/battle-pass`, `/quests`, `/daily-login` | Kill switches, season, rewards |
| Почта и события | `/mail`, `/events`, `/push` | Letters, arena events, push campaigns |
| Магазин | `/store`, `/iap-products`, `/offers` | Real-money catalog, gem sinks, offers |
| Здоровье | `/health`, `/tests`, `/tables` | Live checks, autotests on `main` and open PRs, database browser |
| Журнал и доступ | `/journal`, `/settings`, `/design-system` | Who changed what and why, roles |

## Rules that keep it honest

1. **No typed defaults.** The admin cannot import backend code, so
   `cd backend && npm run admin:defaults` runs the real config readers and writes
   `admin/src/lib/game-defaults.json`. CI fails when it is stale (`admin:defaults:check`).
   Run it after any change to `balance.ts`, `live-config.ts`, runes, halls, frames, IAP or milestones.
2. **No dead knobs.** `admin/src/lib/balance-schema.ts` lists only keys the server reads. Known dead
   keys are named in its header comment. Wire a key in the backend first, then list it.
3. **Kill switches are active flags with value `false`.** The server treats a missing or inactive
   flag as open. Three are read (`admin/src/lib/kill-switches.ts`): `pvp_enabled`, `iap_enabled` and
   `iap_sandbox_enabled`, the test purchases of App Review and TestFlight. While that one is closed they
   are credited to our own accounts only (rule 4), and closed is its everyday state after a release:
   open it before every review (`docs/10_operations/RELEASE_IOS.md`).
   Changes reach every server instance within five minutes.
4. **Every figure comes from a query** (`admin/src/lib/stats.ts`). Real players only: arena bots
   (`auth_provider = 'bot'`) and our own accounts are left out. Own = a staff role, or an account marked
   with «Не считать в статистике» on its card. The mark is the newest `admin_logs` entry with action
   `mark_own` for that user, so there is no schema change and no config restore can lose it. Pages that
   count through Prisma models use `getRealPlayerIds()`. Days are Florida days.
5. **Money leaves a trace.** A reward is a letter, its recipient and an `admin_logs` row in one
   transaction. `auditLog()` writes to `admin_logs`; await it.
6. **Reverting balance** restores only the keys of that publication. A snapshot restores everything,
   hub layout included.
7. **Autotests are read, not copied.** `/tests` asks GitHub Actions for the runs of `main` each time
   (`admin/src/lib/ci.ts`, kept for a minute) and stores nothing. A cancelled check is shown as
   cancelled, never as passed or failed. Set `CI_GITHUB_TOKEN` (read-only) on the panel's Vercel
   project: without it GitHub limits requests by shared address, only three commits are read in
   detail and open PRs are not shown. A new job in `ci.yml` appears on the page by itself; give it
   a Russian name in `NAMES` of `tests/page.tsx`.

## Roles

| Role | Can |
|---|---|
| `admin` | Everything, including balance, daily login rewards and roles |
| `developer` | Content, rewards, letters, kill switches. Balance is refused by the backend |
| `moderator` | Read, reports, bans |

## Removed on 2026-12-23

Skills, feature-flag editor, loot page (now a balance group), minigame sessions, dungeon waves,
item set names, dungeon-level gold/XP, and every "Seed defaults" button (they wrote stale numbers
into the live database).

## Deploy

Merging to `main` does not deploy the panel. See `docs/10_operations/DEPLOY.md`:
`git subtree push --prefix=admin admin-deploy main`.
