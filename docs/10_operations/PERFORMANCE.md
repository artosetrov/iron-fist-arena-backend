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

## 4. The battle bench

`BattleBenchView` (Debug) fights whole duels by itself: the real screen, the real model and the real requests, answered by fights the server's own engine has fought (`backend/scripts/battle-bench-fights.ts`). It throws, spends the Focus, presses FIGHT, watches the finale, and starts the next one.

- **In CI**: workflow **Battle bench** (`.github/workflows/battle-bench.yml`), by hand, with the branch to compare with, or by a push to a branch `perf/battle-…`. Both states fight on one Mac, in turns. `[bench: film slow soak]` in the commit's message asks for more than the numbers: the same two fights on film before and after, a slow network, a hundred fights in a row; the file's head lists them all. `[bench: watch]` is the quick look: this commit alone, two fights, and who works in its longest frames.
- **On a Mac**: `Hexbound/scripts/battle_bench.py <app> <fights.json> <folder> <name>`, then `battle_bench_report.py <run.jsonl> …` puts the runs side by side, `battle_bench_film.py` cuts a film into sheets of small frames.
- **On a phone**: a Debug build, Settings → Developer → *Battle bench at the next launch*, then close the game and open it again: ten fights (`Views/Dev/battle-bench-fights.json`, five recorded ones, twice), then the numbers on the screen in plain words, with a Copy button. For more fights or one of the variables: Xcode, `BATTLE_BENCH=100` in the scheme. Only here are frame rate, heat and the GPU's own time real; Instruments (Metal System Trace, Animation Hitches) can record the same run.

What it tells, by part of a fight (opening, throwing, choice, clash, finale): the gaps between frames, the main thread's own processor time in a frame, the time of all threads, from a press to the picture that answers it, from the call of a sound to its start, memory after each fight and who has not left with it. `BENCH_STALLS=1` names who held the main thread in the late frames, `BENCH_CENSUS=1` counts what the GPU is asked for, `BENCH_SAMPLE=1` keeps the whole call tree.

Reading it:
- The simulator of a CI Mac has a very slow GPU: a fight runs at six to ten frames a second there. That makes it a good judge of what is dear to draw and no judge of a phone's frame rate. The smallest screen (iPhone SE) is held back the least: compare there.
- A CI Mac has 7 GB, a simulator of iOS 26 wants more. It swaps, and after an hour of that GitHub takes it for dead and the log is lost: one or two runs a job. A gap of seconds with a main thread at rest is the Mac's own.
- The stands of an arena duel make its ordinary frame look dearer than it is (see `Canvas` below); a fight against a boss has none.
- The main thread's processor time does not depend on who else is on the Mac. Milliseconds of an M1 are close to an A15's; an A12 needs about twice as long.

What it has shown (2026-12-31):
- A number set on a `PhysicallyBasedMaterial` (a roughness, a metal, a tint with no texture) makes it a kind of its own. The engine builds a shader for every new kind, one at a time, and the setter keeps the main thread waiting for all that were asked for before: 0.2 to 2 s on a simulator, for each. The same number as the `scale` of a white dot of a texture is the kind it has ready, and the picture is the same to the last pixel: that is what `DiceMaterials` is for. New materials of the table go through it. Asked from another thread RealityKit ends the app; the `Program` API of iOS 18 only made it longer.
- A `Canvas` forgets a picture it has not drawn for some 50 ms and loads it onto the GPU anew, on the main thread. Drawn sixty times a second, nothing is loaded twice; at 24 a second, beside another canvas, thirty of fifty pictures are; at the bench's six frames a second all of them, always: that share of the bench's numbers a phone does not have. A picture out of the catalog is unpacked anew each time too: `DuelArt` keeps a fight's pictures unpacked, the kit's plates among them. `preparingForDisplay` alone leaves a small catalog picture (a piece of a common sheet) as it was: `UIImage.unpacked()` copies it out.
- Two canvases that draw many pictures make each other forget them on iOS 18: the stands as two narrow ones loaded some twenty faces a drawing, as one canvas none at 30 a second (2026-12-31, a test app on iOS 18.5). One canvas for one crowd.
- `TextureResource.generate` keeps the main thread waiting until the GPU has taken the picture, and a fight opens with about a hundred of them: `TextureResource.made(from:_:)` does it without the main thread.
- What is used for the first time is learnt in the frame that shows it: the first blow of the first fight took half a second of the main thread, the card's breaking more than a second. `DiceMaterials.ready()` asks for the kinds behind the curtain, `DiceTableScene.rehearse()` shows one piece of each there.
- An `ARView` costs some 0.2 s of a simulator's main thread to make. A fight has two of them, both made behind the curtain.
- A 3D view draws as long as it is in a window, seen or not. `opacity(0)` does not stop it.
- A mask or a shadow over something that moves is drawn aside in every frame. What does not move belongs in a picture.

## 5. The hop in front of every request

Measured 2026-12-29 on production from the same Mac: 49 requests without a sign-in (the answer is a 401, no database work), one at a time and six at once, next to Vercel's log of one player's twelve minutes.

How a fresh copy was told from a warm one. The middleware keeps its per-IP count in the copy's memory, so `X-RateLimit-Remaining: 119` on an answer means the copy has just started. A function writes `Shared Redis is not configured` to the log once per copy.

| What | Measured |
|---|---|
| One at a time, everything warm | 147–246 ms, median 165 |
| The first call of a route nobody had called yet | 151–204 ms: there is no cold start per route |
| One request after 2.5 quiet minutes | 215 ms, on a new middleware copy |
| Six at once | 155–313 ms; 4–5 of the 6 on new middleware copies; twice one of the six took 501 and 895 ms |
| One player, 12 minutes | 12 new copies: 7 of the middleware, 5 of the function |
| A new function copy, from the request's arrival to its first log line (after the sign-in check) | 509–1344 ms |

What follows from it:
- Vercel answers parallel requests with new copies, of the middleware and of the function. A new middleware copy cost 50–150 ms. A new function copy costs 0.35–0.75 s before any sign-in, and more with one: it asks Supabase about the token again and opens its own database connection.
- Copies do not live long. While few players are online, nearly every launch and every burst pays this.
- Do not put the app's bursts in a queue to avoid it: six at once still come back sooner (0.3–0.6 s) than six in a row (about 1 s).

What was done: the middleware no longer stands in front of a request that carries a token (`backend/src/middleware.ts`, `config.matcher`). It keeps the operator tools and the callers without a token. CORS became routing rules (`backend/src/lib/cors.ts`).

To measure the hop on any deployment that has this change, ask the same route with and without an `Authorization` header that is not a Bearer token: both get a 401 from the route without a trip to Supabase, and only the second passes the middleware. From the browser console on `https://api.hexboundapp.com/api/dev/health`:

```js
const hit = async (auth) => { const t = performance.now(); await (await fetch('/api/battle-pass', { cache: 'no-store', headers: auth ? { Authorization: 'probe' } : {} })).arrayBuffer(); return Math.round(performance.now() - t) }
for (const auth of [true, false]) console.log(auth ? 'past the middleware' : 'through it', await Promise.all(Array(6).fill(auth).map(hit)))
```

## 6. Not covered by anything automatic

Frame rate, memory, heat and battery on a phone; Instruments (Time Profiler, Allocations, Leaks, Metal System Trace); sessions of 30 minutes and longer. These need a device and a person.
