import { describe, expect, it, vi } from 'vitest'
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { COMBAT } from '@/lib/game/balance'
import { diceHitProfile, type CharacterStats } from '@/lib/game/combat'
import { createDiceState, previewStrike, publicView, resolveRound, type DiceState } from '@/lib/game/dice'
import { broodItem } from '@/lib/game/brood-sets'
import { TRAITS, TRAIT_WEAPON_IDS, WEAPON_TRAITS, botTrait, traitText, weaponTrait, type WeaponTrait } from '@/lib/game/weapon-traits'

const root = join(__dirname, '../..')
type Row = { id: string; type: string; rarity: string; level: number; cls: string | null; buy: number; sell: number; drop: number; stats: Record<string, number> }
const items = (JSON.parse(readFileSync(join(root, 'scripts/data/item-catalog.snapshot.json'), 'utf8')) as { items: Row[] }).items
const sql = readFileSync(join(root, 'prisma/migrations/20261225d_weapon_traits/migration.sql'), 'utf8')
const HEAD = 0, CHEST = 2, LEGS = 4

/** One round, dice fixed; the foe's strike is out of the way. */
function duel(trait: WeaponTrait | null, atk: number, foeGuard: number, rng = () => 0.5): { s: DiceState; ev: ReturnType<typeof resolveRound> } {
  const s = createDiceState({ id: 'a', name: 'a', maxHp: 1000, hp: 500, hit: 100, agi: 9, trait }, { id: 'b', name: 'b', maxHp: 1000, hit: 100, agi: 1 })
  s.roll = { p: { a: atk, d: CHEST }, o: { a: HEAD, d: foeGuard } }
  return { s, ev: resolveRound(s, rng, () => 0.3) }
}
const rune = (r: ReturnType<typeof duel>, name: string) => r.ev.find((e) => e.t === 'rune' && e.rune === name)

describe('weapon traits in a duel', () => {
  it('poison, bleed and burn keep hurting', () => {
    expect(duel({ key: 'poison', power: 0.1 }, CHEST, LEGS).s.o.dots).toEqual([{ kind: 'poison', dmg: 14, rounds: 2 }])
    expect(duel({ key: 'bleed', power: 0.1 }, CHEST, LEGS).s.o.dots).toEqual([{ kind: 'bleed', dmg: 14, rounds: 1 }])
    expect(duel({ key: 'burn', power: 0.1 }, HEAD, LEGS).s.o.dots).toHaveLength(1)
    expect(duel({ key: 'burn', power: 0.1 }, CHEST, LEGS).s.o.dots).toHaveLength(0)
  })
  it('a blocked strike sets nothing off, except Crush', () => {
    expect(duel({ key: 'poison', power: 0.1 }, CHEST, CHEST).s.o.dots).toHaveLength(0)
    expect(duel(null, CHEST, CHEST).s.o.hp).toBe(1000)
    expect(duel({ key: 'crush', power: 0.25 }, CHEST, CHEST).s.o.hp).toBe(965)
  })
  it('Crush can finish a fight', () => {
    const s = createDiceState({ id: 'a', name: 'a', maxHp: 100, hit: 100, agi: 9, trait: { key: 'crush', power: 0.25 } }, { id: 'b', name: 'b', maxHp: 1000, hp: 5, hit: 1, agi: 1 })
    s.roll = { p: { a: CHEST, d: HEAD }, o: { a: LEGS, d: CHEST } }
    resolveRound(s, () => 0.5, () => 0.3)
    expect([s.finished, s.winner]).toEqual([true, 'p'])
  })
  it('a numbed foe strikes back weaker, once', () => {
    const took = (t: WeaponTrait | null) => { const r = duel(t, CHEST, LEGS); return 500 - r.s.p.hp }
    expect(took({ key: 'chill', power: 0.2 }) / took(null)).toBeCloseTo(0.8, 1)
    expect(duel({ key: 'chill', power: 0.2 }, CHEST, LEGS).s.o.setState?.chilled).toBe(0)
  })
  it('leech heals, focus comes on its chance', () => {
    const hp = (t: WeaponTrait | null) => duel(t, CHEST, LEGS).s.p.hp
    expect(hp({ key: 'leech', power: 0.1 }) - hp(null)).toBe(14)
    expect(rune(duel({ key: 'focus', power: 0.6 }, CHEST, LEGS), TRAITS.focus.name)).toBeTruthy()
    expect(rune(duel({ key: 'focus', power: 0.4 }, CHEST, LEGS), TRAITS.focus.name)).toBeFalsy()
  })
  it('Keen Edge is in the preview the player sees', () => {
    const at = (t: WeaponTrait | null, face: number) => { const s = duel(t, CHEST, LEGS).s; s.roll = { p: { a: face, d: 0 }, o: { a: 0, d: LEGS } }; return previewStrike(s, 'p').expected }
    const keen: WeaponTrait = { key: 'keen', power: 0.2 }
    expect(at(keen, HEAD) / at(null, HEAD)).toBeCloseTo(1.2, 2)
    expect(at(keen, CHEST)).toBe(at(null, CHEST))
  })
  it('the client is told the trait', () => {
    expect(publicView(duel({ key: 'poison', power: 0.1 }, CHEST, LEGS).s).p.trait).toEqual({ key: 'poison', name: 'Venom' })
    expect(publicView(duel(null, CHEST, LEGS).s).p.trait).toBeNull()
  })
  it('magic is harder to dodge', async () => {
    const hero = (cls: string, agi: number) => ({ id: cls, name: cls, class: cls, level: 40, str: 100, agi, vit: 50, end: 50, int: 100, wis: 10, luk: 0, cha: 0, maxHp: 1000, armor: 0, magicResist: 0, combatStance: { attack: 'chest', defense: 'chest' } }) as CharacterStats
    const lost = async (cls: string) => 1 - (await diceHitProfile(hero(cls, 10), hero('warrior', 100))).hit / (await diceHitProfile(hero(cls, 10), hero('warrior', 0))).hit
    expect(await lost('mage') / await lost('warrior')).toBeCloseTo(COMBAT.MAGIC_DODGE_SHARE, 1)
  })
})

describe('weapon traits in the catalog', () => {
  it('every rare+ weapon has a trait of its own rarity, commons none', () => {
    for (const w of items.filter((i) => i.type === 'weapon')) {
      expect(WEAPON_TRAITS[w.id]?.[1], w.id).toBe(['common', 'uncommon'].includes(w.rarity) ? undefined : w.rarity)
    }
    expect(weaponTrait('wpn_rusty_sword')).toBeNull()
  })
  it('each class has a weapon at about 22, 30 and 40', () => {
    for (const cls of ['warrior', 'tank', 'rogue', 'mage']) for (const [from, to] of [[18, 22], [30, 30], [35, 40]]) {
      expect(items.some((i) => i.type === 'weapon' && i.cls === cls && i.level >= from && i.level <= to), `${cls} ${to}`).toBe(true)
    }
  })
  it('a bot fights with its class trait at the rarity of the hero weapon', () => {
    expect(botTrait('rogue', weaponTrait('wpn_excalibur'))).toEqual({ key: 'poison', power: TRAITS.poison.power.legendary })
    expect(botTrait('rogue', null)).toBeNull()
  })
  it('the migration writes the text of the numbers in force and the new items', () => {
    const texts = Object.fromEntries([...sql.matchAll(/^  \('(\w+)', '((?:[^']|'')+)'\)/gm)].filter((m) => !m[2].startsWith('{')).map((m) => [m[1], m[2].replace(/''/g, "'")]))
    expect(texts).toEqual(Object.fromEntries(TRAIT_WEAPON_IDS.filter((id) => !id.startsWith('trophy_') && !id.startsWith('fallen_')).map((id) => [id, traitText(id)])))
    expect(texts.brood_rotshade_weapon).toContain(broodItem('brood_rotshade_weapon')!.effect)
    const rows = [...sql.matchAll(/uuid\(\), '(\w+)', '[^']+', '\w+', '\w+', (\d+), (?:'\w+'|NULL), '(\{.*?\})'::jsonb, (\d+), (\d+), '[^']+', ([\d.]+)/g)]
    expect(rows).toHaveLength(5)
    for (const [, id, level, stats, buy, sell, drop] of rows) {
      const item = items.find((i) => i.id === id)
      expect([+level, JSON.parse(stats), +buy, +sell, +drop], id).toEqual([item?.level, item?.stats, item?.buy, item?.sell, item?.drop])
      expect(existsSync(join(root, `../Hexbound/Hexbound/Resources/Assets.xcassets/Items/${id}.imageset/${id}@3x.png`)), id).toBe(true)
    }
  })
})
