# Performance: how it is measured

Numbers first, then changes. This page says where the numbers come from. The audit they were first taken for: project doc `claude/PERFORMANCE_AUDIT_RESPONSIVENESS_2026-12-29.md`.

## 1. Where a tap's time goes

Measured 2026-12-29 from a Mac in Florida on Wi-Fi, warm HTTP/2 connection, production:

| Leg | Median |
|---|---|
| App ↔ Vercel edge (answer from the edge) | 42–44 ms |
| The same request through to the function in Portland (`pdx1`) and back, no database work | 142–152 ms |
| What the route's own code adds | 5–70 ms (bench below) |
| A new connection (name lookup + TCP + TLS) | about 130 ms more, once |

So a tap that waits for the server waits at least 150 ms from the US east coast, and about 100 ms of it is the road to Oregon. The database (Supabase, `us-west-2`) and the functions (`pdx1`) sit together, which is right; moving only one of them would be worse. The app's answer to this is to not wait: optimistic UI, and animations that cover the trip.

## 2. The server bench

`backend/tests/perf/routes.perf.ts`, workflow **Server speed** (`.github/workflows/perf-server.yml`).

- Real route handlers against a real Postgres 17, filled by the migrations and the seeds. Only the sign-in check and the request limiter are stood in for.
- The branch next to `main` on one machine, each with its own database, measured by the branch's copy of the bench.
- Twice: database on the same machine, and through `tests/perf/lagproxy.mjs`, which holds every packet 1 ms each way. The second is the one to read: in production every statement is a trip to the database, and one statement after another costs what side-by-side statements do not.
- Per route: the first answer of a fresh process, median and p95 of 25 warm answers, the number of statements, and the statements themselves (printed in the job log, group *statements*).
- A whole fight is played: `match/start`, `dice/act`, `dice/resolve` until one falls, `match/complete`.

Run it: push to a branch named `perf/…`, or start the workflow by hand with the branch to compare against. Locally: `PERF_DATABASE_URL=postgres://… npx vitest run --config vitest.perf.config.ts` in `backend/`.

Reading it: routes the branch did not touch move ±10% between runs. A change in the number of statements is exact.

Things the bench showed about Prisma here:
- `updateMany` goes out as `BEGIN`, `UPDATE`, `COMMIT`: three trips. `update` with the same conditions in `where` is one statement and throws `P2025` when no row matches.
- `findUnique` with a nested `select`/`include` is one statement per relation, one after another.
- A dynamic `import()` with a variable in the path sees one folder deep; the bench uses `import.meta.glob`.

## 3. In the app

- `PerfTrace` (`Hexbound/Hexbound/Services/PerfTrace.swift`): `[perf] <span>: N ms, longest frame M ms, frames over 100 ms: K`. Spans: `launch`, `openForge`, `forge`, `forgeToHub`, `gateToHub`, `fightOpen`, `livingDungeon`, `round` (FIGHT → the first blow). Also `os_signpost`, category `perf`. On in Release.
- `NetTrace` (same file): `[net] POST /api/pvp/dice/resolve 200 in 187 ms, 3.1 KB`, one line and one signpost (category `net`) per request. Debug level: Xcode shows it, Console shows it when streaming the device.
- The launch never ends before `minimumBootDuration` (2.6 s, `HexboundApp.swift`): the title's intro. On a good network that floor, not the loading, is the launch time.

## 4. Not covered by anything automatic

Frame rate, memory, heat and battery on a phone; Instruments (Time Profiler, Allocations, Leaks, Metal System Trace); sessions of 30 minutes and longer. These need a device and a person.
