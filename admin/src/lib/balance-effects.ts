import { GAME_DEFAULTS, GAME_FACTS, type GroupId } from './balance-schema'
import { fmt, RARITY_RU } from './ru'

/** What a player will feel. Formulas follow backend/src/lib/game; `c` reads a number by id. */
export interface Effect { rows: [label: string, value: string][]; caption?: string; bars: { label: string; value: number; color?: string }[] }
type Read = (id: string) => number

const f = GAME_FACTS
const scaled = (base: number, level: number) => Math.floor(base * (1 + (level - 1) * f.levelRewardStep))
const hours = (h: number) => `${fmt(Math.round(h * 10) / 10)} ч`
const upgradeCost = (c: Read, n: number) => Math.round(c('item_balance.upgrade_cost_base') * Math.pow(n, c('item_balance.upgrade_cost_exponent')))

export const EFFECTS: Record<GroupId, (c: Read) => Effect> = {
  dice: (c) => {
    const s = 100 * c('dice.damage_scale')
    return {
      rows: [
        ['Перебросов подряд со старта', fmt(Math.floor(c('dice.focus_start') / c('dice.reroll_cost')))],
        ['Раундов до выбора грани', c('dice.focus_per_round') > 0 ? fmt(Math.max(0, Math.ceil((c('dice.set_face_cost') - c('dice.focus_start')) / c('dice.focus_per_round')))) : 'никогда'],
      ],
      caption: 'Урон от обычного удара в 100',
      bars: [{ label: 'Голова', value: s * c('dice.head_mult') }, { label: 'Корпус', value: s * c('dice.chest_mult') }, { label: 'Ноги', value: s * c('dice.legs_mult') }],
    }
  },
  stats: (c) => {
    const hit = (cls: string) => 30 * c(`item_balance.class_damage_scaling/${cls}/multiplier`) + 20
    return {
      rows: [
        ['Танк получает урона', `${Math.round(c('combat.tank_damage_reduction') * 100)} %`],
        ['Здоровье, если живучесть и выносливость 20', fmt(c('item_balance.hp_base') + 20 * c('item_balance.hp_per_vit') + 20 * c('item_balance.hp_per_end'))],
        ['Крит при удаче 30 и ловкости 30', `${fmt(Math.min(c('combat.max_crit_chance'), 30 * (c('combat.crit_per_luk') + c('combat.crit_per_agi'))))} %`],
      ],
      caption: 'Сила удара: 10-й уровень, главная характеристика 30',
      bars: [{ label: 'Воин', value: hit('warrior') }, { label: 'Разб.', value: hit('rogue') }, { label: 'Маг', value: hit('mage') }, { label: 'Танк', value: hit('tank') }],
    }
  },
  stamina: (c) => {
    const perHour = (60 / c('stamina.regen_interval_minutes')) * c('stamina.regen_rate')
    const mult = [1, c('stamina_refill_dr.cost_multipliers/1'), c('stamina_refill_dr.cost_multipliers/2'), c('stamina_refill_dr.cost_multipliers/3')]
    return {
      rows: [
        ['Полный запас с нуля', hours(c('stamina.max') / perHour)],
        ['Боёв с полного запаса', fmt(Math.floor(c('stamina.max') / c('stamina.pvp_cost')))],
        ['Боёв в сутки без гемов', fmt(Math.floor((perHour * 24) / c('stamina.pvp_cost')) + c('stamina.free_pvp_per_day'))],
        ['Здоровье с нуля', hours((100 / c('hp_regen.regen_rate')) * c('hp_regen.regen_interval_minutes') / 60)],
      ],
      caption: 'Цена восполнения за день, гемы',
      bars: Array.from({ length: Math.min(6, c('stamina_refill_dr.daily_cap')) }, (_, i) => ({ label: `${i + 1}-е`, value: Math.ceil(c('gem_costs.stamina_refill') * (mult[i] ?? mult[3])) })),
    }
  },
  rewards: (c) => {
    const win = c('xp_rewards.pvp_win_xp')
    const wins = (level: number) => (win > 0 ? fmt(Math.ceil(f.xpPerLevel[level - 1] / Math.max(1, scaled(win, level)))) : 'никогда')
    return {
      rows: [
        ['Первая победа дня, 1-й уровень', `${fmt(c('gold_rewards.pvp_win_base') * c('first_win_bonus.gold_mult'))} золота`],
        ['Побед до 2-го уровня', wins(1)],
        ['Побед с 49-го до 50-го', wins(49)],
        ['Защитнику за отбитую атаку', `${fmt(Math.floor(c('gold_rewards.pvp_win_base') * c('gold_rewards.defender_reward_share')))} золота`],
      ],
      caption: 'Золото за победу по уровням героя',
      bars: [1, 10, 20, 30, 50].map((l) => ({ label: String(l), value: scaled(c('gold_rewards.pvp_win_base'), l) })),
    }
  },
  upgrade: (c) => {
    let toFive = 0
    let toEight = 0
    for (let n = 1; n <= 8; n++) {
      const chance = n < 6 ? 1 : c(`upgrade_chances/${n - 1}`) / 100
      if (n < 6) toFive += upgradeCost(c, n)
      toEight += upgradeCost(c, n) / chance
    }
    return {
      rows: [['Довести вещь до +5', `${fmt(toFive)} золота`], ['До +8 в среднем, с неудачами', `${fmt(Math.round(toEight))} золота`]],
      caption: 'Цена одной попытки, золото',
      bars: [1, 3, 5, 7, 8, 9, 10].map((n) => ({ label: `+${n}`, value: upgradeCost(c, n) })),
    }
  },
  drop: (c) => {
    const list = ['common', 'uncommon', 'rare', 'epic', 'legendary']
    const sum = list.reduce((a, r) => a + c(`rarity_distribution.${r}`), 0) || 1
    return {
      rows: [['Вещей за 100 боёв на арене', fmt(Math.round(c('drop_chances.pvp') * 100))], ['Вещей с 10 боссов', fmt(c('drop_chances.boss') * 10)]],
      caption: 'Редкость броска, %, без бонуса уровня и удачи',
      bars: list.map((r, i) => ({ label: ['Об.', 'Необ.', 'Ред.', 'Эпик', 'Лег.'][i], value: (c(`rarity_distribution.${r}`) / sum) * 100, color: RARITY_RU[r].color })),
    }
  },
  ranks: (c) => ({
    rows: [
      ['Победа над равным', `+${Math.round(c('elo.k_default') / 2)}`],
      ['Побед над равными от 1 000 до Gold', fmt(Math.max(0, Math.ceil((c('pvp_ranks.gold') - 1000) / Math.max(1, c('elo.k_default') / 2))))],
    ],
    caption: 'Порог ранга',
    bars: [['Silver', 'silver'], ['Gold', 'gold'], ['Plat.', 'platinum'], ['Diam.', 'diamond'], ['Mast.', 'master'], ['Grand.', 'grandmaster']].map(([label, k]) => ({ label, value: c(`pvp_ranks.${k}`) })),
  }),
  mine: (c) => {
    const shifts = 24 / f.mine.hours
    return {
      rows: [
        ['Одно место в сутки', `${fmt(shifts * f.mine.min)} – ${fmt(shifts * f.mine.max)} золота`],
        [`Все ${f.mine.slots} места в сутки`, `${fmt(shifts * f.mine.min * f.mine.slots)} – ${fmt(shifts * f.mine.max * f.mine.slots)} золота`],
        ['Открыть все места', `${fmt(c('gem_costs.gold_mine_buy_slot') * (f.mine.slots - 1))} гемов`],
        ['Ускорение приносит', `${f.mine.min} – ${f.mine.max} золота за ${fmt(c('gem_costs.gold_mine_boost'))} гемов`],
      ],
      bars: [],
    }
  },
  pass: (c) => {
    const need = (level: number) => f.bpXpPerLevel.slice(0, level).reduce((a, b) => a + b, 0)
    const per = c('battle_pass.bp_xp_per_pvp')
    const fights = (level: number) => (per > 0 ? fmt(Math.ceil(need(level) / per)) : 'никогда')
    return {
      rows: [['До 10-го уровня одними боями', fights(10)], ['До 30-го одними боями', fights(30)]],
      caption: 'Очки за одно действие',
      bars: [['Арена', 'pvp'], ['Этаж', 'dungeon_floor'], ['Задание', 'quest'], ['Достиж.', 'achievement']].map(([label, k]) => ({ label, value: c(`battle_pass.bp_xp_per_${k}`) })),
    }
  },
  hero: (c) => ({
    rows: [
      ['Сумка после всех расширений', `${fmt(Number(GAME_DEFAULTS['inventory.base_slots']) + c('inventory.max_expansions') * c('inventory.expand_amount'))} мест`],
      ['Все расширения', `${fmt(c('inventory.max_expansions') * c('inventory.expand_cost_gold'))} золота`],
      ['Побед на расширение, 1-й уровень', fmt(Math.ceil(c('inventory.expand_cost_gold') / Math.max(1, c('gold_rewards.pvp_win_base'))))],
    ],
    caption: 'Опыт на следующий уровень',
    bars: [1, 10, 20, 30, 40, 49].map((l) => ({ label: String(l), value: f.xpPerLevel[l - 1] })),
  }),
  price: (c) => {
    const win = Math.max(1, c('gold_rewards.pvp_win_base'))
    const p = (k: string) => c(`consumable.price.${k}`)
    return {
      rows: [
        ['Побед на большое зелье стамины', fmt(Math.ceil(p('stamina_potion_large') / win))],
        ['Побед на малое зелье здоровья', fmt(Math.ceil((p('health_potion_small') / win) * 10) / 10)],
      ],
      caption: 'Цена, золото',
      bars: [['Ст. М', 'stamina_potion_small'], ['Ст. С', 'stamina_potion_medium'], ['Ст. Б', 'stamina_potion_large'], ['Зд. М', 'health_potion_small'], ['Зд. С', 'health_potion_medium'], ['Зд. Б', 'health_potion_large']].map(([label, k]) => ({ label, value: p(k) })),
    }
  },
}
