#!/usr/bin/env python3
"""SQL that gives the arena's 150 bots the strength in plan.json, and the SQL that puts them back.

  python3 scripts/arena_bots/sql.py apply      # one transaction; safe to run again; aborts unless the result matches the plan
  python3 scripts/arena_bots/sql.py rollback   # the bots as #410 dressed them (backup.json, production, 2026-12-28 21:36 ET)
  python3 scripts/arena_bots/sql.py check      # a query that prints the digest of what is in the database
  python3 scripts/arena_bots/sql.py digest     # the digest of the plan

Names, faces, halls, frames and nests are not touched: they are in production
since 2026-12-28 21:36 ET. Writing to production is a step of its own and needs
Art's word. Every statement touches only accounts with auth_provider = 'bot'.

A bot is a line `name|stats|hp,armor,resist,score|gear|talents|runes`:
  gear     three characters a thing: its place among the items by catalog_id (base 36, two), its sharpening
  talents  two a node: its place among the class's nodes by node_key (base 36), its rank
  runes    two a rune: the face (0-5 attack, 6-b guard), its place among the class's rune nodes by node_key
"""
import hashlib, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, '../../backend/scripts/data')
STATS = ['str', 'agi', 'vit', 'end', 'int', 'wis', 'luk', 'cha']
DIGITS = '0123456789abcdefghijklmnopqrstuvwxyz'
load = lambda name: json.load(open(os.path.join(HERE, name)))
q = lambda s: "'" + s.replace("'", "''") + "'"

ITEMS = load('item-order.json')  # catalog ids of production's gear, COLLATE "C"
NODES = sorted(n['k'] for n in json.load(open(os.path.join(DATA, 'passive-tree.snapshot.json'))))
RUNES = load('rune-nodes.json')  # rune key -> its talent node

def compact(b):
    nodes = [n for n in NODES if n.startswith(b['class'] + '.')]
    runes = sorted(RUNES[b['class']], key=lambda r: RUNES[b['class']][r])
    gear = ''.join(DIGITS[ITEMS.index(i) // 36] + DIGITS[ITEMS.index(i) % 36] + DIGITS[up] for i, up in b['gear'].values())
    talents = ''.join(DIGITS[nodes.index(k)] + str(r) for k, r in b['talents'].items())
    worn = ''.join(DIGITS[d * 6 + f] + str(runes.index(k)) for d, die in enumerate(('atk', 'grd')) for f, k in enumerate(b['runes'][die]) if k)
    return '|'.join([b['name'], ','.join(str(b['stats'][s]) for s in STATS), f"{b['max_hp']},{b['armor']},{b['magic_resist']},{b['gear_score']}", gear, talents, worn])

def rune_case():
    out = []
    for cls in sorted(RUNES):
        keys = sorted(RUNES[cls], key=lambda r: RUNES[cls][r])
        out.append(f"WHEN '{cls}' THEN (ARRAY[{','.join(q(k.split('.')[1]) for k in keys)}])")
    return ' '.join(out)

LINES = """SELECT b.character_name || '|' || concat_ws(',', b.str, b.agi, b.vit, b."end", b.int, b.wis, b.luk, b.cha) || '|' || concat_ws(',', b.max_hp, b.armor, b.magic_resist, b.gear_score) || '|' ||
  coalesce((SELECT string_agg(e.equipped_slot || ':' || i.catalog_id || ':' || e.upgrade_level, ' ' ORDER BY e.equipped_slot::text COLLATE "C") FROM equipment_inventory e JOIN items i ON i.id = e.item_id WHERE e.character_id = b.id AND e.is_equipped), '') || '|' ||
  coalesce((SELECT string_agg(n.node_key || ':' || p.current_rank, ' ' ORDER BY n.node_key COLLATE "C") FROM character_passives p JOIN passive_nodes n ON n.id = p.node_id WHERE p.character_id = b.id), '') || '|' ||
  coalesce((SELECT string_agg(r.die || ':' || r.face_index || ':' || r.rune_key, ' ' ORDER BY r.die COLLATE "C", r.face_index) FROM character_die_runes r WHERE r.character_id = b.id), '') AS line
FROM characters b JOIN users u ON u.id = b.user_id WHERE u.auth_provider = 'bot'"""
CHECK = f"SELECT count(*) AS bots, md5(string_agg(line, E'\\n' ORDER BY line COLLATE \"C\")) AS digest FROM ({LINES}) l;"

APPLY = """BEGIN;
CREATE TEMP TABLE plan ON COMMIT DROP AS
SELECT c.id, c.class::text AS cls, string_to_array(r[2], ',')::int[] AS s, string_to_array(r[3], ',')::int[] AS d, r[4] AS gear, r[5] AS talents, r[6] AS runes
FROM (SELECT string_to_array(line, '|') AS r FROM regexp_split_to_table($bots$
{rows}
$bots$, E'\\n') AS line WHERE line <> '') p
JOIN characters c ON c.character_name = r[1] JOIN users u ON u.id = c.user_id AND u.auth_provider = 'bot';
DELETE FROM equipment_inventory WHERE character_id IN (SELECT id FROM plan);
DELETE FROM character_die_runes WHERE character_id IN (SELECT id FROM plan);
DELETE FROM character_passives WHERE character_id IN (SELECT id FROM plan);
WITH it AS (SELECT id, item_type::text AS t, row_number() OVER (ORDER BY catalog_id COLLATE "C") - 1 AS i FROM items WHERE item_type <> 'consumable'),
w AS (SELECT p.id, it.id AS item, it.t, strpos('{digits}', substr(x.s, 3, 1)) - 1 AS up, row_number() OVER (PARTITION BY p.id, it.t ORDER BY x.k) AS nth
  FROM plan p CROSS JOIN LATERAL (SELECT k, substr(p.gear, k * 3 + 1, 3) AS s FROM generate_series(0, length(p.gear) / 3 - 1) k) x
  JOIN it ON it.i = (strpos('{digits}', substr(x.s, 1, 1)) - 1) * 36 + strpos('{digits}', substr(x.s, 2, 1)) - 1)
INSERT INTO equipment_inventory (id, character_id, item_id, upgrade_level, is_equipped, equipped_slot)
SELECT gen_random_uuid()::text, id, item, up, true, (CASE WHEN t = 'accessory' THEN 'relic' WHEN t = 'necklace' THEN 'amulet' WHEN t = 'ring' AND nth = 2 THEN 'ring2' ELSE t END)::"EquippedSlot" FROM w;
WITH n AS (SELECT id, split_part(node_key, '.', 1) AS cls, row_number() OVER (PARTITION BY split_part(node_key, '.', 1) ORDER BY node_key COLLATE "C") - 1 AS i FROM passive_nodes WHERE is_active)
INSERT INTO character_passives (id, character_id, node_id, current_rank)
SELECT gen_random_uuid()::text, p.id, n.id, substr(x.s, 2, 1)::int
FROM plan p CROSS JOIN LATERAL (SELECT substr(p.talents, k * 2 + 1, 2) AS s FROM generate_series(0, length(p.talents) / 2 - 1) k) x
JOIN n ON n.cls = p.cls AND n.i = strpos('{digits}', substr(x.s, 1, 1)) - 1;
INSERT INTO character_die_runes (id, character_id, die, face_index, rune_key)
SELECT gen_random_uuid()::text, p.id, CASE WHEN f < 6 THEN 'atk' ELSE 'grd' END, f % 6, p.cls || '.' || (CASE p.cls {runes} END)[r]
FROM plan p CROSS JOIN LATERAL (SELECT strpos('{digits}', substr(p.runes, k * 2 + 1, 1)) - 1 AS f, substr(p.runes, k * 2 + 2, 1)::int + 1 AS r FROM generate_series(0, length(p.runes) / 2 - 1) k) x;
UPDATE characters c SET str = s[1], agi = s[2], vit = s[3], "end" = s[4], int = s[5], wis = s[6], luk = s[7], cha = s[8],
  max_hp = d[1], current_hp = d[1], armor = d[2], magic_resist = d[3], gear_score = d[4], updated_at = now()
FROM plan p WHERE c.id = p.id;
DO $$ DECLARE n int; h text; BEGIN
  SELECT count(*), md5(string_agg(line, E'\\n' ORDER BY line COLLATE "C")) INTO n, h FROM ({lines}) l;
  IF (SELECT count(*) FROM plan) <> {n} OR n <> {n} OR h <> '{digest}' THEN RAISE EXCEPTION 'not the plan: % planned, % bots, digest %', (SELECT count(*) FROM plan), n, h; END IF;
END $$;
COMMIT;
"""

def digest(bots):
    lines = []
    for b in bots:
        lines.append('|'.join([b['name'], ','.join(str(b['stats'][s]) for s in STATS), f"{b['max_hp']},{b['armor']},{b['magic_resist']},{b['gear_score']}",
            ' '.join(f'{s}:{i}:{u}' for s, (i, u) in sorted(b['gear'].items())),
            ' '.join(f'{k}:{r}' for k, r in sorted(b['talents'].items())),
            ' '.join(f'{d}:{f}:{k}' for d in ('atk', 'grd') for f, k in enumerate(b['runes'][d]) if k)]))
    return hashlib.md5('\n'.join(sorted(lines, key=str.encode)).encode()).hexdigest()

def apply():
    bots = load('plan.json')
    fill = {'{rows}': '\n'.join(map(compact, bots)), '{digits}': DIGITS, '{runes}': rune_case(), '{lines}': LINES, '{n}': str(len(bots)), '{digest}': digest(bots)}
    out = APPLY
    for k, v in fill.items(): out = out.replace(k, v)
    return out

def rollback():
    bots, cols = load('backup.json'), STATS + ['max_hp', 'current_hp', 'armor', 'magic_resist', 'gear_score']
    bot = "(SELECT c.id FROM characters c JOIN users u ON u.id = c.user_id WHERE u.auth_provider = 'bot')"
    rows = ',\n'.join('(' + ', '.join([q(b['id'])] + [str(b[c]) for c in cols] + [q(' '.join(f'{s}:{i}:{u}' for s, (i, u) in b['gear'].items()))]) + ')' for b in bots)
    names = ', '.join(f'"{c}"' for c in cols)
    return ('BEGIN;\n' + ''.join(f'DELETE FROM {t} WHERE character_id IN {bot};\n' for t in ('equipment_inventory', 'character_die_runes', 'character_passives'))
            + f'CREATE TEMP TABLE was ON COMMIT DROP AS SELECT * FROM (VALUES\n{rows}\n) AS b(id, {names}, gear) WHERE id IN {bot};\n'
            + 'UPDATE characters c SET ' + ', '.join(f'"{c}" = b."{c}"' for c in cols) + ', updated_at = now() FROM was b WHERE c.id = b.id;\n'
            + 'INSERT INTO equipment_inventory (id, character_id, item_id, upgrade_level, is_equipped, equipped_slot)\n'
            + "SELECT gen_random_uuid()::text, b.id, i.id, split_part(g, ':', 3)::int, true, split_part(g, ':', 1)::\"EquippedSlot\"\n"
            + "FROM was b, unnest(string_to_array(b.gear, ' ')) g JOIN items i ON i.catalog_id = split_part(g, ':', 2);\nCOMMIT;\n")

if __name__ == '__main__':
    what = {'apply': apply, 'rollback': rollback, 'check': lambda: CHECK, 'digest': lambda: digest(load('plan.json'))}.get(sys.argv[1] if len(sys.argv) > 1 else '')
    print(what() if what else __doc__)
