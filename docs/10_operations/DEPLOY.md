# Hexbound — Deploy Guide

*Source of truth: this file + Vercel dashboard + live repo config (`.github/workflows/ci.yml`, `backend/next.config.ts`, `admin/vercel.json`, `Hexbound/Config/`). Updated: 2026-04-19*

---

## Overview

| Service | Platform | Trigger | URL |
|---------|----------|---------|-----|
| Backend API | Vercel | Push to `origin/main` | `api.hexboundapp.com` |
| Admin Panel | Vercel | Manual `git subtree push --prefix=admin admin-deploy main` | Vercel project URL |
| Landing Site | Vercel (manual) | Push to `artosetrov/hexbound-landing` `main` | `hexboundapp.com` |
| iOS App | TestFlight | `fastlane beta` (manual) | TestFlight |

## Backend Deploy

**Automatic on push to `origin/main`.**

```
git push origin main
  → Vercel detects push
  → Runs: npm install → prisma generate → next build
  → Deploys to production
```

**Vercel project**: `hexbound-backend` (`prj_XbOGDTioVSx9uCibkGq3JI92sVJS`)

**Build command** (from `backend/package.json`):
```
prisma generate && next build
```

**Function region: `pdx1` (Portland, AWS us-west-2), pinned in `backend/vercel.json`.** The Supabase database (`gqnyozmqbhgzprsftdzp`) and its pooler live in us-west-2. Until 2026-12-17 the functions ran in the default `iad1` (Washington), so every query crossed the continent (~70 ms each). `/pvp/match/start` makes about 15 queries in a row and `/pvp/match/complete` makes 25–30, so the player waited 1–3 s before and after each fight. Keep the functions in the same region as the database. If the database moves, move `regions` with it. Shared Redis (Upstash) is hit on every request (rate limit, ban cache), so its primary region should match as well.

**Work after the response:** side effects that the response doesn't carry go through `afterResponse()` (`src/lib/after-response.ts`, Next `after()` → Vercel `waitUntil`). This covers quests, weekly challenges, battle pass XP, achievements, guild challenges, defender level-up and the leaderboard cache in `/pvp/match/complete`. The result screen doesn't wait for them, and they still run to the end.

**Environment variables** (set in Vercel Dashboard):
- `DATABASE_URL` — Supabase Postgres (pooled, port 6543)
- `DIRECT_URL` — Supabase Postgres (direct, port 5432)
- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`
- `SUPABASE_JWT_SECRET`
- `CORS_ORIGINS` — who may read the API from a browser. Read **when the project is built**: the CORS headers are routing rules (`backend/src/lib/cors.ts` → `next.config.ts`), not code that runs per request. After changing it, redeploy.
- `NEXT_PUBLIC_APP_URL`
- `UPSTASH_REDIS_REST_URL`, `UPSTASH_REDIS_REST_TOKEN` — shared rate limiting (without them each lambda keeps its own in-memory counters). The Upstash integration from the Vercel Marketplace injects `KV_REST_API_URL` / `KV_REST_API_TOKEN` instead; `shared-kv.ts` reads either pair.
- `BOT_TICKET_SECRET` — HMAC for bot-match tickets
- `INTERACTIVE_COMBAT_V1` — interactive combat flag
- **IAP:** `APPLE_IAP_KEY_ID`, `APPLE_IAP_ISSUER_ID`, `APPLE_IAP_PRIVATE_KEY`, `APPLE_IAP_ENVIRONMENT`, `APPLE_BUNDLE_ID` — `/verify-receipt` **rejects every purchase in production** when these are missing. `APPLE_IAP_ENVIRONMENT` (`production` by default) only picks the environment asked first; a 404 there is retried in the other one. That is how App Review and TestFlight purchases (sandbox, production-signed build) succeed. Production logs mark them `Sandbox transaction … accepted in production`.
- **Apple webhook:** `APPLE_APP_APPLE_ID`, `APPLE_ROOT_CERTS` (or `APPLE_ROOT_CERTS_DIR`) — `/iap/apple-notifications` returns 503 until set
- **Push:** `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_AUTH_KEY` (.p8 contents), `APNS_BUNDLE_ID`, `APNS_ENV=production`
- **Cron:** `CRON_SECRET` — Vercel Cron auth for `/api/cron/*` (`backend/vercel.json`)
- **Observability:** `HEXBOUND_SENTRY_DSN` is an iOS xcconfig value, not a Vercel var
- Optional: `ANALYTICS_BACKEND=noop`, `ANALYTICS_DEBUG=true`, `DEV_ROUTES_ENABLED=true` (re-exposes `/api/dev/*` in prod)

Full list with comments: `backend/.env.example`.

**The per-IP ceiling.** `backend/src/middleware.ts` counts 120 requests a minute per address, but only for the requests it stands in front of: the operator tools (`/api/dev/*`) and requests with no `Authorization` header. A request with a token goes straight to its route (`PERFORMANCE.md` → *The hop in front of every request*). The count lives in each copy's memory unless the Redis variables above are set, so it is looser than the number says. The ceiling for every request, token or not, belongs to the platform: keep a Vercel Firewall rule on the project (Firewall → Custom Rules): *path starts with `/api/` → rate limit by IP, fixed window 60 s, 300 requests, answer 429*. It cannot live in this repo: `vercel.json` rules can only deny or challenge.

### Preview Deploys

Every push to any branch creates a Vercel preview URL. Use for testing before merge to main.

### Validation Gates

GitHub Actions now runs `.github/workflows/ci.yml` on `push` and `pull_request` for `main`-relevant changes:

- `Backend Build & Test` — `npm ci`, `prisma generate`, `vitest`, `docs:balance:check`, `next build`
- `Admin Build` — `npm ci`, `prisma generate`, `next build`
- `Prisma Schema & Migration Drift Check` — backend/admin schema diff + `scripts/check_schema_drift.py`
- `Ladder Parity` — `scripts/check_ladder_parity.py`
- `iOS Release Config` — `Hexbound/scripts/check_release_config.py`
- `iOS Build` — `xcodebuild` on `macos-15` (Debug, no signing) — the only compile step for iOS outside a developer Mac

This does **not** replace Vercel deploys, but it does catch build/test/schema regressions before or alongside production pushes.

## Admin Deploy

**NOT automatic.** Requires manual subtree push.

```bash
# Step 1: Push monorepo
git push origin main

# Step 2: Push admin subtree (REQUIRED for admin to update)
git subtree push --prefix=admin admin-deploy main
```

**Vercel project**: `admin` (`prj_BiMipu3CdZ5topnENQxd9H2svcOc`)

**Build command** (from `admin/vercel.json`):
```
prisma generate && next build
```

**Environment variables** (set in Vercel Dashboard):
- `DATABASE_URL`, `DIRECT_URL` — same Supabase DB as backend
- `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`
- `NEXT_PUBLIC_API_URL` — backend API URL

### Preview Deploys

Admin preview deploys are tied to the `admin-deploy` repo, not to monorepo pushes on `origin`. If you only push `origin/main`, backend updates but admin does not.

## Database Migrations

See `docs/10_operations/DATABASE_MIGRATIONS.md` for full guide.

**Quick version:**
```bash
# Create migration locally
cd backend && npm run db:migrate:dev -- --name add_feature_x

# Copy schema to admin
cp backend/prisma/schema.prisma admin/prisma/schema.prisma

# Deploy migration to production explicitly:
cd backend && npm run db:migrate:deploy
```

`next build` does **not** run `prisma migrate deploy` automatically. Treat migration apply as a separate production step.

## iOS Deploy

See `docs/10_operations/RELEASE_IOS.md` for full guide.

Operational note:

- iOS runtime config now lives in `Hexbound/Config/*.xcconfig`
- real local values belong in ignored `Hexbound/Config/Local.secrets.xcconfig`
- Fastlane release credentials belong in ignored `Hexbound/fastlane/Appfile.local` or CI env vars

## Rollback

### Backend/Admin (Vercel)
1. Go to Vercel Dashboard → Deployments
2. Find last working deployment
3. Click "..." → "Promote to Production"

### Database
- Prisma migrations are forward-only
- For emergency rollback: write a new migration that reverts the change
- Never use `prisma migrate reset` on production

### iOS
- TestFlight: remove build from testing group
- App Store: use Vercel-style rollback (submit previous version)

## Common Mistakes

| Mistake | Impact | Fix |
|---------|--------|-----|
| Forgot admin subtree push | Admin panel stays on old version | `git subtree push --prefix=admin admin-deploy main` |
| Forgot backend/admin schema sync | CI drift check fails; admin Prisma can lag behind backend | Copy backend → admin schema before commit |
| Pushed without testing | Broken production | Vercel instant rollback |
| Assumed Vercel build applies migrations | New code references missing columns | Run `cd backend && npm run db:migrate:deploy` explicitly |
