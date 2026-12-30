#!/usr/bin/env python3
"""The Book's list of all runes: `Resources/HowTo/runes.json` out of the server's catalogue
(`backend/src/lib/game/runes.ts`) and the Russian below.

    python3 scripts/howto_runes.py            writes it
    python3 scripts/howto_runes.py --check    CI: fails when a rune changed and the Book did not,
                                              or a rune has no spirit in the fight

Changing a rune's words changes the English line kept here beside the Russian one: read the
Russian again, then write.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'Hexbound/Hexbound/Resources/HowTo/runes.json'
APP = ROOT / 'Hexbound/Hexbound'

# key: (name, what it does, the English the translation was made from)
RU = {
    'warrior.wrath': ('Гнев', 'Попал: +1 фокус', 'On hit: +1 Focus'),
    'warrior.blade': ('Клинок', 'Эта грань бьёт на 15% сильнее', 'This face hits 15% harder'),
    'warrior.mail': ('Кольчуга', 'Пропущенный удар слабее на 40%', 'Hits taken −40%'),
    'warrior.endurance': ('Стойкость', 'Отбил: лечит 20% здоровья', 'On block: heal 20% HP'),
    'warrior.frenzy': ('Неистовство', 'Попал: второй удар в 40% силы', 'On hit: a second strike at 40%'),
    'warrior.bulwark': ('Оплот', 'Отбил: лечит 20% здоровья и +1 фокус', 'On block: heal 20% HP and +1 Focus'),
    'warrior.headsman': ('Палач', 'У врага меньше 40% здоровья: крит ×2, не отбить', 'Enemy under 40% HP: crit ×2, can’t be blocked'),
    'warrior.beast': ('Зверь', 'Удар ×1.8 в любое место, но в этом раунде тебе больнее на 15%', '×1.8 to any zone; you take +15% this round'),
    'warrior.oath': ('Клятва', 'Удары в другие места слабее на 30%, твой удар сильнее на 20%', 'Other zones −30%; your strike +20%'),
    'rogue.dagger': ('Кинжал', 'Отбили: 60% удара всё равно проходит', 'If blocked: 60% still lands'),
    'rogue.bloodletting': ('Кровопускание', 'Попал: в следующем раунде кровь на 25% удара', 'On hit: bleed 25% next round'),
    'rogue.evasion': ('Уклон', 'Отбил: +3 фокуса', 'On block: +3 Focus'),
    'rogue.smoke': ('Дым', 'С шансом 20% удар в другое место мимо', '20%: a strike at another zone misses'),
    'rogue.shadowstrike': ('Теневой удар', 'Бьёшь первым: крит, и не отбить', 'Striking first: crits and can’t be blocked'),
    'rogue.riposte': ('Рипост', 'Отбил: ответ в 140% твоего удара', 'On block: counter for 140% of your hit'),
    'rogue.venom': ('Яд', 'Попал: яд на 20% удара, 2 раунда', 'On hit: poison 20% for 2 rounds'),
    'rogue.vanish': ('Исчезновение', 'С шансом 35% удар по тебе мимо, и +1 фокус', '35%: a strike at you misses, +1 Focus'),
    'rogue.reaper': ('Жнец', 'Крит ×1.5; отравленный враг не отобьёт', 'Crit ×1.5; unblockable on a poisoned foe'),
    'mage.spark': ('Искра', 'Урон +15%, Стена не спасёт', '+15% damage, ignores Wall'),
    'mage.mana': ('Мана', 'Выпала: +1 фокус', 'On land: +1 Focus'),
    'mage.barrier': ('Барьер', 'Пропущенный удар слабее на 30%', 'Hits taken −30%'),
    'mage.mirror': ('Зеркало', 'Отбил: 60% удара летит назад', 'On block: reflect 60% back'),
    'mage.flame': ('Пламя', 'Стена не спасёт; попал: горит на 20% удара, 2 раунда', 'Ignores Wall; on hit: burn 20% for 2 rounds'),
    'mage.flow': ('Поток', 'Выпала: +2 фокуса', 'On land: +2 Focus'),
    'mage.frost': ('Иней', 'Ударили сюда: кость атаки врага замёрзла, удар слабее на 30%', 'Struck here: freeze — their attack die locks, −30%'),
    'mage.meteor': ('Метеор', 'Не слабее ×1.2, и не отбить', 'At least ×1.2 and can’t be blocked'),
    'mage.time': ('Время', 'Выпала: +1 фокус и назад цена замены кости атаки', 'On land: +1 Focus, and refunds an attack-die action'),
    'tank.ram': ('Таран', 'Урон +15%; по ногам: защита сбита на 2 раунда', '+15% damage; on legs the sweep lasts 2 rounds'),
    'tank.stone': ('Камень', 'Пропущенный удар слабее на 30%', 'Hits taken −30%'),
    'tank.thorns': ('Шипы', 'Пропустил: 25% удара достаётся тому, кто бил', 'On take: 25% goes back to the attacker'),
    'tank.fortify': ('Укрепление', 'Отбил: лечит 20% здоровья', 'On block: heal 20% HP'),
    'tank.challenge': ('Вызов', 'Урон +20%; попал: его следующий удар придётся в твой щит', '+20% damage; on hit: their next attack lands on your guard'),
    'tank.wall': ('Стена', 'Удары в другие места слабее на 40%', 'Other zones −40%'),
    'tank.unbreakable': ('Несокрушимость', 'Удары слабее на 25%; когда здоровья меньше половины, удар снимает не больше 10%', 'Hits −25%; under 50% HP a hit takes ≤ 10% HP'),
    'tank.bastion': ('Бастион', 'Удары в другие места слабее на 30%; 30% каждого удара летит назад', 'Other zones −30%; reflects 30% of every hit'),
    'tank.earthshatter': ('Землетрясение', 'Попал: с шансом 50% оглушит, и враг пропустит удар', 'On hit: 50% stun — they skip their next strike'),
}


def catalogue():
    source = (ROOT / 'backend/src/lib/game/runes.ts').read_text()
    table = source[source.index('const TABLE'):source.index('export const RUNES')]
    role, out = None, []
    for line in table.split('\n'):
        if head := re.match(r'  (\w+): \[$', line): role = head[1]
        elif row := re.match(r"    \['(\w+)', '(\w+)', '(\w+)', '[^']+', '([^']+)', '([^']+)'\],", line):
            out.append((role, *row.groups()))
    return out


def spirit_missing(slug):
    """What a rune needs to be seen in a fight (docs/08_prompts/RUNE_FX_PROMPTS.md). Without its
    line it speaks in words; with the line and no picture nothing is shown at all."""
    needs = {
        'its line in RuneSpiritFX.swift': f'"{slug}": (.' in (APP / 'Views/Combat/Dice/RuneSpiritFX.swift').read_text(),
        'its power in DiceRunePower.swift': f'"{slug}"' in (APP / 'Models/DiceRunePower.swift').read_text(),
        f'its picture rune-fx-{slug}': (APP / f'Resources/Assets.xcassets/RuneFX/rune-fx-{slug}.imageset').is_dir(),
    }
    return [what for what, is_there in needs.items() if not is_there]


def main():
    runes, wrong = [], []
    for role, slug, tier, die, name, desc in catalogue():
        key = f'{role}.{slug}'
        wrong += [f'{key}: no spirit in the fight, {what} is missing' for what in spirit_missing(slug)]
        if key not in RU:
            wrong.append(f'{key}: no Russian in howto_runes.py')
            continue
        ru_name, ru, made_from = RU[key]
        if made_from != desc: wrong.append(f'{key}: the rune now says "{desc}", its Russian was made from "{made_from}"')
        runes.append({'asset': f'rune-{role}-{slug}', 'class': role, 'tier': tier, 'die': die,
                      'name': {'en': name, 'ru': ru_name}, 'text': {'en': desc, 'ru': ru}})
    wrong += [f'{key}: in howto_runes.py, not in the game' for key in RU.keys() - {f"{r[0]}.{r[1]}" for r in catalogue()}]
    text = json.dumps(runes, ensure_ascii=False, indent=1) + '\n'
    if '--check' in sys.argv:
        if not OUT.exists() or OUT.read_text() != text: wrong.append('runes.json is old: python3 scripts/howto_runes.py')
    elif not wrong:
        OUT.write_text(text)
    print('\n'.join(wrong) if wrong else f'ok: {len(runes)} runes in the Book, each with its spirit in the fight')
    sys.exit(bool(wrong))


if __name__ == '__main__':
    main()
