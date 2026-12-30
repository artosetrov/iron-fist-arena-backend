/**
 * The numbers on the back of the Forge card (GET /api/characters/creation-options
 * `preview`): every origin with no class and with each class, counted by the
 * server's own pipeline.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'

const { configMock } = vi.hoisted(() => ({
  configMock: { getGameConfig: vi.fn(), getGameConfigs: vi.fn() },
}))

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: configMock.getGameConfig,
  getGameConfigs: configMock.getGameConfigs,
}))

import { NO_CLASS, creationPreview } from '../../src/lib/game/creation-preview'
import { CLASS_BONUSES, ORIGIN_BONUSES } from '../../src/lib/game/creation-stats'

describe('creationPreview', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    // No overrides in GameConfig: every formula runs on its default.
    configMock.getGameConfig.mockImplementation(async (_key: string, fallback: unknown) => fallback)
    configMock.getGameConfigs.mockImplementation(async (defaults: Record<string, unknown>) => defaults)
  })

  it('has every origin, with no class and with each class', async () => {
    const preview = await creationPreview()
    expect(Object.keys(preview).sort()).toEqual(Object.keys(ORIGIN_BONUSES).sort())
    for (const row of Object.values(preview)) {
      expect(Object.keys(row).sort()).toEqual([NO_CLASS, ...Object.keys(CLASS_BONUSES)].sort())
    }
  })

  it('counts an Orc Warrior: STR 16, VIT 12, INT 9', async () => {
    const { orc } = await creationPreview()
    // 80 + 5·12 + 3·10; ⌊2·10 + 0.5·16⌋; ⌊2·10 + 0.5·9⌋; ⌊1.9·16 + 2⌋
    expect(orc.warrior).toEqual({ maxHp: 170, armor: 28, magicResist: 24, strike: 32 })
  })

  it('has no strike until a class is chosen', async () => {
    const { human } = await creationPreview()
    // Human: CHA 12, WIS 11. ⌊2·11 + 0.5·10⌋ = 27
    expect(human[NO_CLASS]).toEqual({ maxHp: 160, armor: 25, magicResist: 27, strike: null })
  })

  it('a Warlock strikes with Intellect and Wisdom, a Guardian with Strength and Vitality', async () => {
    const { demon, skeleton } = await creationPreview()
    // Demon Warlock: INT 15, WIS 14 → ⌊1.4·15 + 0.25·14 + 2⌋
    expect(demon.mage.strike).toBe(26)
    // Skeleton Guardian: STR 10, VIT 13 → ⌊1.3·10 + 0.3·13 + 2⌋
    expect(skeleton.tank.strike).toBe(18)
  })
})
