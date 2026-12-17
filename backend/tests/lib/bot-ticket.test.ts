import { afterEach, describe, expect, it } from 'vitest'
import { BOT_TICKET_SECRET_MISSING, createBotBattleTicketId, deterministicBattleSeed, seedOpponentKey } from '@/lib/game/bot-ticket'

const originalSecret = process.env.BOT_TICKET_SECRET

afterEach(() => {
  if (originalSecret === undefined) {
    delete process.env.BOT_TICKET_SECRET
  } else {
    process.env.BOT_TICKET_SECRET = originalSecret
  }
})

describe('createBotBattleTicketId', () => {
  it('requires BOT_TICKET_SECRET', () => {
    delete process.env.BOT_TICKET_SECRET

    expect(() => createBotBattleTicketId('char-1', 'bot-1', 123, 0)).toThrow(BOT_TICKET_SECRET_MISSING)
  })

  it('creates stable signed bot ticket ids', () => {
    process.env.BOT_TICKET_SECRET = 'test-secret'

    const ticketId = createBotBattleTicketId('char-1', 'bot-1', 123, 7)

    expect(ticketId).toMatch(/^bot_[a-f0-9]{32}$/)
    expect(createBotBattleTicketId('char-1', 'bot-1', 123, 7)).toBe(ticketId)
    expect(createBotBattleTicketId('char-1', 'bot-1', 124, 7)).not.toBe(ticketId)
  })

  it('stops matching once another fight is recorded', () => {
    process.env.BOT_TICKET_SECRET = 'test-secret'

    expect(createBotBattleTicketId('char-1', 'bot-1', 123, 8))
      .not.toBe(createBotBattleTicketId('char-1', 'bot-1', 123, 7))
  })
})

describe('deterministicBattleSeed', () => {
  it('returns the same seed until a fight is recorded, so /prepare cannot reroll', () => {
    process.env.BOT_TICKET_SECRET = 'test-secret'

    const seed = deterministicBattleSeed('char-1', 'opp-1', 10, '"aggressive"')
    expect(seed).toBe(deterministicBattleSeed('char-1', 'opp-1', 10, '"aggressive"'))
    expect(seed).toBeGreaterThan(0)
    expect(seed).toBeLessThanOrEqual(0x7fffffff)
    expect(deterministicBattleSeed('char-1', 'opp-1', 11, '"aggressive"')).not.toBe(seed)
    expect(deterministicBattleSeed('char-1', 'opp-2', 10, '"aggressive"')).not.toBe(seed)
  })

  it('falls back to null without a secret', () => {
    delete process.env.BOT_TICKET_SECRET

    expect(deterministicBattleSeed('char-1', 'opp-1', 10, 'null')).toBeNull()
  })
})

describe('seedOpponentKey', () => {
  it('maps every id of one bot class to one key, so new bot ids are no new seeds', () => {
    expect(seedOpponentKey('npc_mage_1_1700000000000')).toBe('npc:mage')
    expect(seedOpponentKey('npc_mage_7_1800000000000')).toBe('npc:mage')
    expect(seedOpponentKey('npc_')).toBe('npc:warrior')
  })

  it('keeps a revenge attack on its own ticket', () => {
    expect(seedOpponentKey('char-2', 'rev-1')).toBe('char-2:revenge:rev-1')
    expect(seedOpponentKey('char-2', null)).toBe('char-2')
  })
})
