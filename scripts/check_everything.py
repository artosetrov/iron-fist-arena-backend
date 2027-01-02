#!/usr/bin/env python3
"""Every check the repo has, in one run.

    python3 scripts/check_everything.py                  # the repo's own checks: Python, Node, ffmpeg
    python3 scripts/check_everything.py --list           # what there is, and what each one guards
    python3 scripts/check_everything.py --only icons,lettering
    python3 scripts/check_everything.py --group backend  # tests, simulations, build (after npm ci + prisma generate)
    python3 scripts/check_everything.py --group admin    # the admin panel builds (same)
    python3 scripts/check_everything.py --group ios      # on a Mac: the app compiles, Debug and Release
    python3 scripts/check_everything.py --group all

It never stops at the first failure: every check runs, one table comes out, and
the exit code is 1 when a gate failed. A check whose tool is not on this machine
is skipped and says which tool it wanted. The same list, on clean machines and
with a real database and Macs, is the "Everything" workflow
(.github/workflows/everything.yml).

Before 2026-12-31 the checks lived in three places that did not agree: a list in
CLAUDE.md, the jobs of ci.yml, and scripts that neither mentioned. And nothing
compiled the app the way it ships: CI built Debug only, so a helper left outside
`#if DEBUG` broke the first Archive of 1.0.7 and not one check before it.

A new check goes into CHECKS below, once, and both places run it.
"""
from __future__ import annotations

import argparse
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


@dataclass
class Check:
    id: str
    guards: str                      # what breaks for the player or the team when this fails
    cmd: list[str] | None = None     # a command, run from `cwd`
    fn: object = None                # or a function returning (ok, last line)
    cwd: str = '.'
    group: str = 'repo'
    needs: list[str] = field(default_factory=list)   # programs that must be on PATH
    gate: bool = True                # False: reported, never fails the run
    timeout: int = 600
    env: dict[str, str] = field(default_factory=dict)
    tell: str | None = None          # the line of the output worth showing (a regex); else the last one


def conflict_markers():
    """A merge left half-done compiles in no language."""
    marker = re.compile(r'^(<<<<<<< |=======$|>>>>>>> )', re.M)
    tracked = subprocess.run(['git', 'ls-files', '*.swift', '*.ts', '*.tsx', '*.prisma'],
                             cwd=ROOT, capture_output=True, text=True).stdout.split('\n')
    hit = [f for f in tracked if f and (ROOT / f).is_file()
           and marker.search((ROOT / f).read_text(errors='ignore'))]
    return (not hit, f'{len(tracked) - 1} files, no markers' if not hit else 'markers in: ' + ', '.join(hit[:5]))


def project_files():
    """A .swift or .metal file that is not in project.pbxproj silently does not compile."""
    src = ROOT / 'Hexbound' / 'Hexbound'
    on_disk = sum(1 for p in src.rglob('*') if p.suffix in ('.swift', '.metal'))
    pbx = (ROOT / 'Hexbound' / 'Hexbound.xcodeproj' / 'project.pbxproj').read_text()
    in_proj = len(re.findall(r'in Sources \*/ = \{isa = PBXBuildFile', pbx))
    return (on_disk == in_proj, f'on disk {on_disk}, in the Xcode project {in_proj}')


def dev_screens():
    """Views/Dev exists only in Debug. A line of code left outside `#if DEBUG` there compiles on a
    test phone and breaks the Archive: 2026-12-31, an extension written after the closing #endif."""
    loose = []
    for path in sorted((ROOT / 'Hexbound' / 'Hexbound' / 'Views' / 'Dev').rglob('*.swift')):
        depth = 0
        for number, raw in enumerate(path.read_text().splitlines(), 1):
            line = raw.strip()
            if line.startswith('#if'):
                depth += 1
            elif line.startswith('#endif'):
                depth -= 1
            elif depth == 0 and line and not line.startswith(('//', '/*', '*', 'import ', '@preconcurrency import ')):
                loose.append(f'{path.name}:{number}')
                break
    files = len(list((ROOT / 'Hexbound' / 'Hexbound' / 'Views' / 'Dev').rglob('*.swift')))
    return (not loose, f'{files} files, each wholly inside #if DEBUG' if not loose
            else 'code outside #if DEBUG: ' + ', '.join(loose[:6]))


def xcodebuild(configuration: str) -> list[str]:
    # A folder of its own: Xcode's own build products, and an Archive under way, are left alone.
    derived = Path(tempfile.gettempdir()) / f'skargath-check-{configuration.lower()}'
    return ['xcodebuild', 'build', '-project', 'Hexbound.xcodeproj', '-scheme', 'Hexbound',
            '-configuration', configuration, '-destination', 'generic/platform=iOS',
            '-derivedDataPath', str(derived), '-quiet',
            'CODE_SIGNING_ALLOWED=NO', 'CODE_SIGNING_REQUIRED=NO']


PY = sys.executable or 'python3'

CHECKS: list[Check] = [
    # ── The repo agrees with itself ──
    Check('conflicts', 'no merge was left half-done', fn=conflict_markers),
    Check('project-files', 'every Swift and Metal file is in the Xcode project', fn=project_files),
    Check('dev-screens', 'the developer-only screens stay out of the build that ships', fn=dev_screens),
    Check('schemas', 'backend and admin read the same database schema',
          ['diff', '-q', 'backend/prisma/schema.prisma', 'admin/prisma/schema.prisma']),
    Check('schema-drift', 'every table and column has its migration', [PY, 'scripts/check_schema_drift.py']),
    Check('release-config', 'the app is pointed at the real server and has its keys',
          [PY, 'scripts/check_release_config.py', '--allow-missing-local-values'], cwd='Hexbound'),
    Check('secrets', 'no key or password is in the repo', [PY, 'scripts/check_tracked_secrets.py']),
    Check('admin-guards', 'every admin page, route and action asks who is calling', [PY, 'scripts/check_admin_guards.py']),
    Check('unlocks', 'a building opens at the same level in the app and on the server', [PY, 'scripts/check_building_unlocks.py']),
    Check('ladder', 'the PvP ladder is the same in the app, the server and the admin panel', [PY, 'scripts/check_ladder_parity.py']),
    Check('client-numbers', 'the app does not keep balance numbers of its own', ['bash', 'scripts/check_ios_backend_drift.sh']),

    # ── What the player sees and hears ──
    Check('a11y', 'every icon-only button has a VoiceOver label', [PY, 'scripts/check_a11y.py']),
    Check('lettering', 'words fit the plates they stand on', [PY, 'scripts/check_plate_lettering.py']),
    Check('icons', 'every icon is painted, no system symbols', [PY, 'scripts/check_painted_icons.py']),
    Check('fanfare', 'the victory trumpets sound only where something was won', [PY, 'scripts/check_fanfare.py']),
    Check('russian', 'every thing has its Russian name, and WorldRussian.swift is current',
          [PY, 'scripts/l10n/world_russian.py', '--check']),
    Check('shouts', "every hero's shout is recorded, in both languages", [PY, 'scripts/npc_voice/hero_shouts.py']),
    Check('audio', 'the sounds are mixed: takes of one sound as loud as each other, nothing clips',
          [PY, 'scripts/check_audio_levels.py'], needs=['ffmpeg'], timeout=1500),
    Check('book', 'every game is explained in the Book', [PY, 'scripts/check_howto.py']),
    Check('book-runes', 'every rune is in the Book and has its spirit in the fight', [PY, 'scripts/howto_runes.py', '--check']),
    Check('lore-clues', 'every lead of the lore trail is still in the Book on the site, word for word',
          [PY, 'scripts/check_lore_clues.py'], needs=['network']),
    Check('tokens', 'the admin panel shows the same colours and sizes as the app',
          [PY, 'scripts/ds-drift-check.py'], gate=False),

    # ── The game plays ──
    Check('living-places', 'the living dungeons and their map agree', [PY, 'scripts/living_places.py', '--check']),
    Check('living-worlds', 'every living dungeon plays through to its end',
          ['node', 'scripts/check_living_worlds.mjs'], needs=['node'], timeout=900),

    # ── The server (after `npm ci` and `npx prisma generate` in backend/) ──
    Check('server-tests', 'the server does what its tests say: fights, rewards, purchases, limits',
          ['npx', 'vitest', 'run'], cwd='backend', group='backend', needs=['npx'], timeout=1800, tell=r'^Tests\s'),
    Check('balance-docs', 'the balance doc says what the code says',
          ['npm', 'run', '--silent', 'docs:balance:check'], cwd='backend', group='backend', needs=['npm']),
    Check('admin-numbers', "the admin panel shows the game's current numbers",
          ['npm', 'run', '--silent', 'admin:defaults:check'], cwd='backend', group='backend', needs=['npm']),
    Check('live-duels', 'twenty thousand live duels end, and end the same for both players',
          ['npx', 'vitest', 'run', 'tests/lab/live-soak.test.ts'], cwd='backend', group='backend',
          needs=['npx'], timeout=1800, env={'LIVE_SOAK': '20000'}, tell=r'^Tests\s'),
    # The two labs only print tables, they judge nothing: here they are run short, to see that
    # thousands of fights still go through the real engine without an error. Short means well
    # under a minute: each lab is one unbroken piece of work, and vitest calls a worker that has
    # been silent for 60 s an error ("Timeout calling onTaskUpdate") though the lab passed. At
    # full length (`npm run sim:courage`, ten minutes) that error always comes; the tables are
    # printed before it.
    Check('bosses', 'every boss still fights every build to the end',
          ['npx', 'vitest', 'run', 'tests/lab/boss-lab.test.ts'], cwd='backend', group='backend',
          needs=['npx'], timeout=1800, env={'BOSS_LAB': '1', 'BOSS_LAB_N': '300'}, tell=r'^Tests\s'),
    Check('courage', 'a weaker hero still fights a stronger one to the end, with Courage and without',
          ['npx', 'vitest', 'run', 'tests/lab/courage-lab.test.ts'], cwd='backend', group='backend',
          needs=['npx'], timeout=1800, env={'COURAGE_LAB': '1', 'COURAGE_FIGHTS': '1'}, tell=r'^Tests\s'),
    Check('server-build', 'the server builds as Vercel builds it',
          ['npx', 'next', 'build'], cwd='backend', group='backend', needs=['npx'], timeout=1800),

    # ── The admin panel (after `npm ci` and `npx prisma generate` in admin/) ──
    Check('admin-build', 'the admin panel builds', ['npx', 'next', 'build'], cwd='admin', group='admin',
          needs=['npx'], timeout=1800),

    # ── The app (a Mac with Xcode) ──
    Check('app-debug', 'the app compiles as it runs on a test phone (Debug)',
          xcodebuild('Debug'), cwd='Hexbound', group='ios', needs=['xcodebuild'], timeout=3600),
    Check('app-release', 'the app compiles as it goes to the App Store (Release)',
          xcodebuild('Release'), cwd='Hexbound', group='ios', needs=['xcodebuild'], timeout=3600),
]

GROUPS = ['repo', 'backend', 'admin', 'ios']


def online() -> bool:
    import urllib.request
    try:
        urllib.request.urlopen('https://www.hexboundapp.com', timeout=8)
        return True
    except Exception:
        return False


def missing(check: Check) -> str | None:
    for tool in check.needs:
        if tool == 'network':
            if not online():
                return 'the site cannot be reached from here'
        elif not shutil.which(tool):
            return f'no {tool} on this machine'
    if check.group == 'ios' and platform.system() != 'Darwin':
        return 'needs a Mac'
    if check.group in ('backend', 'admin') and not (ROOT / check.cwd / 'node_modules').is_dir():
        return f'run `npm ci && npx prisma generate` in {check.cwd}/ first'
    return None


def last_line(text: str, tell: str | None = None) -> str:
    lines = [re.sub(r'\x1b\[[0-9;]*m', '', l).strip() for l in text.splitlines()]
    lines = [l for l in lines if l and not set(l) <= set('=-─⎯ ')]
    if tell:
        told = [l for l in lines if re.search(tell, l)]
        if told:
            return re.sub(r'\s+', ' ', told[-1])[:140]
    return lines[-1][:140] if lines else ''


def run(check: Check) -> tuple[str, str, float, str]:
    """(verdict, last line, seconds, full output)"""
    why = missing(check)
    if why:
        return 'SKIP', why, 0.0, ''
    start = time.time()
    if check.fn:
        try:
            ok, line = check.fn()
            out = line
        except Exception as error:  # a broken check is a failed check
            ok, line, out = False, f'{type(error).__name__}: {error}', repr(error)
    else:
        try:
            done = subprocess.run(check.cmd, cwd=ROOT / check.cwd, capture_output=True, text=True,
                                  timeout=check.timeout, env={**os.environ, **check.env})
            ok, out = done.returncode == 0, (done.stdout or '') + (done.stderr or '')
            line = last_line(done.stdout or out, check.tell) or ('ok' if ok else f'exit code {done.returncode}')
        except subprocess.TimeoutExpired as late:
            ok, line = False, f'no answer in {check.timeout} s'
            out = ((late.stdout or b'').decode(errors='ignore') if isinstance(late.stdout, bytes) else (late.stdout or ''))
    verdict = 'OK' if ok else ('FAIL' if check.gate else 'NOTE')
    return verdict, line, time.time() - start, out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--group', default='repo', help='repo (default), backend, admin, ios, all; several with commas')
    ap.add_argument('--only', help='ids of the checks to run, with commas')
    ap.add_argument('--list', action='store_true', help='print the checks and stop')
    ap.add_argument('--summary', help='also write the table as Markdown to this file (appended)')
    args = ap.parse_args()

    groups = GROUPS if args.group == 'all' else args.group.split(',')
    unknown = [g for g in groups if g not in GROUPS]
    if unknown:
        ap.error(f'no such group: {", ".join(unknown)} (there are: {", ".join(GROUPS)}, all)')
    chosen = [c for c in CHECKS if c.group in groups]
    if args.only:
        ids = args.only.split(',')
        unknown = [i for i in ids if i not in {c.id for c in CHECKS}]
        if unknown:
            ap.error(f'no such check: {", ".join(unknown)}')
        chosen = [c for c in CHECKS if c.id in ids]

    if args.list:
        for c in CHECKS:
            where = '' if c.group == 'repo' else f'  [{c.group}]'
            print(f'{c.id:15} {c.guards}{where}{"" if c.gate else "  (reported, not a gate)"}')
        return 0

    rows = []
    for c in chosen:
        if sys.stdout.isatty():
            print(f'… {c.id}', end='\r', flush=True)
        verdict, line, seconds, out = run(c)
        print(f'{verdict:5} {c.id:15} {seconds:5.0f} s  {line}', flush=True)
        if verdict == 'FAIL':
            tail = [l for l in out.splitlines() if l.strip()][-25:]
            print('\n'.join('      │ ' + l[:200] for l in tail))
        rows.append((c, verdict, line, seconds))

    failed = [c.id for c, v, _, _ in rows if v == 'FAIL']
    skipped = [c.id for c, v, _, _ in rows if v == 'SKIP']
    noted = [c.id for c, v, _, _ in rows if v == 'NOTE']
    passed = sum(1 for _, v, _, _ in rows if v == 'OK')
    print()
    print(f'{passed} passed, {len(failed)} failed, {len(skipped)} skipped, {len(noted)} noted, of {len(rows)}')
    if failed:
        print('failed: ' + ', '.join(failed))
    if skipped:
        print('not run here: ' + ', '.join(skipped))

    if args.summary:
        mark = {'OK': '✅', 'FAIL': '❌', 'SKIP': '⏭', 'NOTE': '📝'}
        with open(args.summary, 'a') as f:
            f.write(f'### {", ".join(groups)}: {passed} passed, {len(failed)} failed, {len(skipped)} skipped\n\n')
            f.write('| | Check | What it guards | Result |\n|---|---|---|---|\n')
            for c, verdict, line, seconds in rows:
                cell = line.replace('|', '\\|')
                f.write(f'| {mark[verdict]} | `{c.id}` | {c.guards} | {cell} ({seconds:.0f} s) |\n')
            f.write('\n')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
