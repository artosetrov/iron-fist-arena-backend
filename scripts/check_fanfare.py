#!/usr/bin/env python3
"""
check_fanfare.py — the victory trumpets sound only where something was won.

Art has asked for this three times: 2026-12-25 ("the trumpets at every boss's
entrance"), the same day again (they were still there, under the boss's name),
and 2026-12-26 ("you put the victory trumpets in many places where nothing is
happening"). Each time the cause was the same. One brass fanfare lies in the
bundle under several plain names: `battle_victory`, `epic_horn_fanfare`,
`seal_stamp` and `ui_level_up` are one file, byte for byte. A name that reads
like a stamp or a tick gets used for a small thing, and the trumpets play: on
the Begin button of a mini-game, on a right answer, under a boss's name.

What this gate checks
---------------------
1. The fanfare is every SFX file with the bytes of `battle_victory.caf`. Each
   Swift call of one of its cases, and each `SND.play('<name>')` in the living
   worlds, must stand on the list below with what was won there. A new place
   fails the build until it is on the list, which is the moment to ask whether
   the trumpets belong there; a place that is gone must leave the list.
2. The musical sting `victory-fanfare.mp3` plays only through
   `AudioManager.playVictorySting()`, which keeps quiet when the victory
   emblem's horn has just sounded for the same win.
3. No sound of the deeds page (`Resources/Deeds/s`) is the fanfare. That page
   comes from a prototype with its own copies of the game's sounds; the two
   copies that were the fanfare (`seal_stamp.mp3`, `battle_victory.mp3`) are
   refused by their checksum if a fresh copy of the prototype brings them back.

The horn of the victory emblem (`victory_horn`) is another sound and is not
watched here: it plays once, under the emblem, at the end of a won fight.

Usage
-----
    python3 scripts/check_fanfare.py            # fail on anything off the list
    python3 scripts/check_fanfare.py --report   # every place the fanfare plays
"""
import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / 'Hexbound' / 'Hexbound'
SFX = APP / 'Resources' / 'Audio' / 'SFX'
REPORT = '--report' in sys.argv

# Where the trumpets may sound, and what was won there.
SWIFT = {
    ('Views/Achievements/AchievementsViewModel.swift', 'sealStamp'): 'an achievement is claimed',
    ('Views/Components/LevelUpModalView.swift', 'epicHornFanfare'): 'a new level',
    ('Views/Arena/RankUpCeremonyView.swift', 'epicHornFanfare'): 'a new arena rank',
    ('Views/Hub/CharacterViewModel.swift', 'uiLevelUp'): 'prestige',
    ('Views/Combat/CombatResultDetailView.swift', 'battleVictory'): 'a won fight that had no emblem before its card',
    ('Views/Combat/Dice/DiceBattleViewModel.swift', 'battleVictory'): "a guardian beaten in his lair, where no emblem plays",
    ('Views/Minigames/DescentViewModel.swift', 'battleVictory'): 'a whole Descent run won',
    ('Views/Minigames/CartRide/CartRideStage.swift', 'epicHornFanfare'): 'the cart rode to the very bottom',
    ('Views/Minigames/CartRide/SecretChestView.swift', 'epicHornFanfare'): 'a hot secret chest opened',
}
WORLDS = {
    'worlds/realm_of_light.js': 'the last boss of the Realm of Light falls',
    'worlds/infernal_throne.js': 'the last boss of the Infernal Throne falls',
}
STING = 'victory-fanfare.mp3'
STING_HOME = 'Persistence/AudioManager.swift'
# The fanfare as the deeds prototype ships it (two encodings of the same four seconds).
DEEDS_FANFARE = {'9640fa5a82986013456824adc91b9b3b', '9077e3083b8263e49bb4e7d6da8ba296'}


def md5(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


def code(text):
    """Line comments blanked: a note about a sound is not a call."""
    return '\n'.join(re.sub(r'//.*', '', line) for line in text.split('\n'))


def main():
    problems, places = [], []

    reference = SFX / 'battle_victory.caf'
    if not reference.exists():
        sys.exit(f'{reference.relative_to(ROOT)} is gone: tell this script which file the fanfare is now')
    brass = md5(reference)
    names = sorted(f.stem for f in SFX.glob('*.caf') if md5(f) == brass)
    catalog = (APP / 'Persistence' / 'SFXCatalog.swift').read_text()
    cases = {m[1]: m[2] for m in re.finditer(r'case (\w+) = "(\w+)"', catalog) if m[2] in names}

    # 1. Swift calls of the fanfare's cases.
    seen = set()
    pattern = re.compile(r'\.(' + '|'.join(map(re.escape, cases)) + r')\b') if cases else None
    for path in sorted(APP.rglob('*.swift')):
        rel = path.relative_to(APP).as_posix()
        if rel == 'Persistence/SFXCatalog.swift' or rel.startswith('Views/Dev/') or not pattern:
            continue
        for number, line in enumerate(code(path.read_text()).split('\n'), 1):
            for m in pattern.finditer(line):
                key = (rel, m[1])
                seen.add(key)
                why = SWIFT.get(key)
                places.append((f'{rel}:{number}', f'.{m[1]}', why or 'NOT ON THE LIST'))
                if why is None:
                    problems.append(f'Hexbound/Hexbound/{rel}:{number}: .{m[1]} is the victory fanfare ({cases[m[1]]}.caf)')
    for key in sorted(set(SWIFT) - seen):
        problems.append(f'{key[0]}: .{key[1]} is on the list in scripts/check_fanfare.py and no longer in the code: take it off')

    # 1b. The living worlds play the game's files by name.
    worlds = APP / 'Resources' / 'LivingWorlds'
    by_name = re.compile(r"""['"](""" + '|'.join(map(re.escape, names)) + r""")['"]""")
    played = set()
    for path in sorted(worlds.rglob('*.js')):
        rel = path.relative_to(worlds).as_posix()
        for number, line in enumerate(code(path.read_text()).split('\n'), 1):
            for m in by_name.finditer(line):
                played.add(rel)
                why = WORLDS.get(rel)
                places.append((f'LivingWorlds/{rel}:{number}', m[1], why or 'NOT ON THE LIST'))
                if why is None:
                    problems.append(f'Resources/LivingWorlds/{rel}:{number}: {m[1]} is the victory fanfare')
    for rel in sorted(set(WORLDS) - played):
        problems.append(f'LivingWorlds/{rel} is on the list in scripts/check_fanfare.py and plays no fanfare any more: take it off')

    # 2. The musical sting goes through the one door.
    for path in sorted(APP.rglob('*.swift')):
        rel = path.relative_to(APP).as_posix()
        if rel == STING_HOME or rel.startswith('Views/Dev/'):
            continue
        for number, line in enumerate(code(path.read_text()).split('\n'), 1):
            if STING in line:
                problems.append(f'Hexbound/Hexbound/{rel}:{number}: plays {STING} itself; '
                                'use AudioManager.shared.playVictorySting(), which keeps quiet after the emblem\'s horn')

    # 3. The deeds page carries no copy of it.
    deeds = APP / 'Resources' / 'Deeds' / 's'
    for path in sorted(deeds.glob('*.mp3')) if deeds.exists() else []:
        if md5(path) in DEEDS_FANFARE:
            problems.append(f'Resources/Deeds/s/{path.name} is the victory fanfare again (a fresh copy of the prototype?): '
                            'put a sound of its own name there, see Hexbound/CLAUDE.md, "The victory fanfare"')

    if REPORT:
        print(f'The fanfare is {len(names)} file(s) with the same bytes: ' + ', '.join(names))
        for where, what, why in places:
            print(f'  {where}  {what}  — {why}')
    if problems:
        print('\n'.join(problems))
        print(f'\n{len(problems)} place(s) where the victory trumpets are not expected.\n'
              'The fanfare is for a win: an achievement, a level, a rank, a run or a dungeon finished.\n'
              'For a button, a stamp, a tick or a step use a sound of that thing '
              '(.stampSlam, .waxStamp, .uiConfirm, .gongHit …).\n'
              'If the trumpets do belong there, add the place to the list in scripts/check_fanfare.py with what was won.')
        return 1
    print(f'Fanfare: {len(places)} places, all on the list.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
