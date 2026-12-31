import { describe, expect, it } from 'vitest'
import { fightEndFigures } from '@/lib/game/dice-record'

describe('fightEndFigures: how a settled fight stood, for the fight_end event', () => {
  it('reads both sides and counts the rounds the player changed a die in', () => {
    const actives = { dice: { p: { hp: 41.6, maxHp: 639 }, o: { hp: 0, maxHp: 490 } } }
    const choices = [
      { dice: { player_action: { type: 'reroll', die: 'a' } } },
      { dice: { player_action: null } },
      { dice: {} },
      { dice: { player_action: { type: 'set', die: 'd', face: 0 } } },
    ]
    expect(fightEndFigures(actives, choices)).toEqual({ rounds: 4, actions: 2, hpLeft: 42, hpMax: 639, foeHpLeft: 0, foeHpMax: 490 })
  })

  it('gives nulls and zeros for a row without dice', () => {
    expect(fightEndFigures(null, null)).toEqual({ rounds: 0, actions: 0, hpLeft: null, hpMax: null, foeHpLeft: null, foeHpMax: null })
    expect(fightEndFigures({ p1: [] }, 'x')).toMatchObject({ rounds: 0, hpLeft: null })
  })
})
