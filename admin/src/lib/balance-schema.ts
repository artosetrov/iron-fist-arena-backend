import defaults from './game-defaults.json'

/**
 * The balance panel: which numbers it shows and how it explains them.
 *
 * There are NO default values here on purpose. They come from
 * game-defaults.json, generated from backend code (npm run admin:defaults in
 * backend/). A key the server does not read must not be listed: the panel
 * would offer a knob that does nothing. Known dead ones: stamina.boss,
 * stamina.training, gold_rewards.training_*, xp_rewards.training_*,
 * win_streak.*, combat.rogue_execute_* (dice duels skip it), gem_costs.extra_pvp_combat, extra_pvp.*, skills.*, repair.*.
 */
export const GAME_DEFAULTS = defaults.config as Record<string, unknown>
export const GAME_FACTS = defaults.facts

export type GroupId = 'dice' | 'stats' | 'stamina' | 'rewards' | 'upgrade' | 'drop' | 'ranks' | 'mine' | 'pass' | 'hero' | 'price'

export interface BalanceGroup { id: GroupId; title: string; icon: string; locked?: string }

const f = GAME_FACTS
const ru = (n: number) => n.toLocaleString('ru-RU')

export const BALANCE_GROUPS: BalanceGroup[] = [
  { id: 'dice', title: 'Бой на костях', icon: 'ui-dice' },
  { id: 'stats', title: 'Сила героев', icon: 'icon-strength' },
  { id: 'stamina', title: 'Стамина и здоровье', icon: 'icon-stamina' },
  { id: 'rewards', title: 'Награды за бой', icon: 'icon-gold', locked: `награда растёт на ${Math.round(f.levelRewardStep * 100)} % за уровень, серия из 3, 5 и 8 побед даёт +15, +30 и +50 % золота.` },
  { id: 'upgrade', title: 'Кузница', icon: 'npc-smith-face', locked: `ремонт стоит ${f.repair.goldPerPoint} золота за пункт прочности, эпик ×${ru(f.repair.rarity.epic)}, легендарка ×${ru(f.repair.rarity.legendary)}.` },
  { id: 'drop', title: 'Добыча', icon: 'icon-chest', locked: 'после нескольких пустых бросков подряд редкость растёт сама.' },
  { id: 'ranks', title: 'Рейтинг и подбор', icon: 'icon-pvp-rating', locked: 'стартовый рейтинг 1 000.' },
  { id: 'mine', title: 'Шахта', icon: 'building-gold-mine', locked: `смена ${f.mine.hours} часа, ${f.mine.min}–${f.mine.max} золота за место, до ${f.mine.slots} мест.` },
  { id: 'pass', title: 'Battle Pass', icon: 'building-battlepass', locked: 'уровень N стоит 100 + 50 × N очков.' },
  { id: 'hero', title: 'Сумка, таланты, престиж', icon: 'icon-backpack', locked: `весь опыт до 50-го уровня: ${ru(f.xpPerLevel.reduce((a, b) => a + b, 0))}.` },
  { id: 'price', title: 'Цены зелий', icon: 'icon-potion', locked: 'защитный свиток и осколок в магазине не продаются.' },
]

export interface BalanceParam {
  /** Unique id in the panel. Equals the config key, plus a path for a number inside a JSON value. */
  id: string
  group: GroupId
  key: string
  path: (string | number)[]
  title: string
  hint: string
  unit: string
  min: number
  max: number
  step: number
}

type Row = [group: GroupId, id: string, title: string, hint: string, unit: string, min: number, max: number, step: number]

const ROWS: Row[] = [
  ['dice', 'dice.head_mult', 'Удар в голову', 'множитель урона', '×', 1, 3, 0.05],
  ['dice', 'dice.chest_mult', 'Удар в корпус', 'множитель урона', '×', 0.5, 2, 0.05],
  ['dice', 'dice.legs_mult', 'Удар по ногам', 'ещё сбивает защиту на раунд', '×', 0.5, 2, 0.05],
  ['dice', 'dice.damage_scale', 'Общая сила ударов', 'больше число, короче бой', '×', 0.5, 3, 0.05],
  ['dice', 'dice.damage_variance', 'Разброс урона', 'в обе стороны', 'доля', 0, 0.5, 0.01],
  ['dice', 'dice.focus_start', 'Фокус в начале', '', '', 0, 10, 1],
  ['dice', 'dice.focus_per_round', 'Фокус за раунд', '', '', 0, 5, 1],
  ['dice', 'dice.focus_max', 'Предел фокуса', '', '', 1, 15, 1],
  ['dice', 'dice.reroll_cost', 'Цена переброса', '', 'фокуса', 1, 10, 1],
  ['dice', 'dice.set_face_cost', 'Цена выбора грани', '', 'фокуса', 1, 10, 1],
  ['dice', 'dice.window_ms', 'Время на ход', 'таймер на экране', 'мс', 2000, 60000, 500],
  ['dice', 'dice.max_rounds', 'Раундов в бою', 'потом решает здоровье', '', 3, 30, 1],
  ['dice', 'dice.fatigue_start_round', 'Усталость с раунда', '', '', 1, 30, 1],
  ['dice', 'dice.fatigue_per_round', 'Усталость за раунд', 'прибавка к урону', 'доля', 0, 1, 0.01],
  ['dice', 'dice.boss_phase2_hp', 'Ярость босса', 'второй кубик ниже этой доли здоровья', 'доля', 0, 1, 0.05],
  ['dice', 'dice.boss_second_die_mult', 'Второй кубик босса', 'сила удара', '×', 0, 2, 0.05],
  ['dice', 'dice.mage_ward', 'Щит мага', 'против монстров, от полного здоровья; 0 выключает', 'доля', 0, 1, 0.01],
  ['dice', 'dice.rogue_ward', 'Щит разбойника', 'против монстров, от полного здоровья; 0 выключает', 'доля', 0, 1, 0.01],
  ['dice', 'level_gap.free_levels', 'Босс выше героя: уровней даром', 'боссы подземелий и звери мира; дальше каждый уровень в счёт', 'уровней', 0, 50, 1],
  ['dice', 'level_gap.step', 'Босс выше героя: шаг за уровень', 'удар героя слабее, удар босса сильнее на эту долю; 0 выключает', 'доля', 0, 0.25, 0.01],
  ['dice', 'level_gap.cap', 'Босс выше героя: предел', 'больше этого разница уровней не даёт', 'доля', 0, 0.9, 0.05],
  ['dice', 'level_gap.from_level', 'Босс выше героя: с какого уровня босса', 'ниже правило молчит: Учебный лагерь остаётся как есть; 1 включает везде', 'уровень', 1, 50, 1],
  ['dice', 'courage.share', 'Кураж: сколько отнять у сильного', 'вызвал сильного: доля его перевеса, которая уходит; 0 выключает. Работает только с флагом courage', 'доля', 0, 1, 0.05],
  ['dice', 'courage.cap', 'Кураж: предел', 'больше этого удар слабого не вырастет', 'доля', 0, 1, 0.05],
  ['dice', 'dice.skip_gems', 'Пропуск боя', 'остаток боя сразу, автобоем; 0 выключает; нужен флаг fight_skip', 'гемов', 0, 1000, 1],
  ['dice', 'dice.focus_potion_wins', 'Зелье фокуса', 'раз за бой, только боссы подземелий; 0 выключает', 'побед на арене', 0, 100, 1],

  ['stats', 'item_balance.class_damage_scaling/warrior/multiplier', 'Воин', 'урон за единицу силы', '×', 0.5, 4, 0.1],
  ['stats', 'item_balance.class_damage_scaling/rogue/multiplier', 'Разбойник', 'урон за единицу ловкости', '×', 0.5, 4, 0.1],
  ['stats', 'item_balance.class_damage_scaling/mage/multiplier', 'Маг', 'урон за единицу интеллекта', '×', 0.5, 4, 0.1],
  ['stats', 'item_balance.class_damage_scaling/tank/multiplier', 'Танк', 'урон за единицу силы', '×', 0.5, 4, 0.1],
  ['stats', 'combat.tank_damage_reduction', 'Урон по танку', 'доля, которая проходит', 'доля', 0.3, 1, 0.01],
  ['stats', 'combat.crit_multiplier', 'Критический урон', '', '×', 1, 4, 0.05],
  ['stats', 'combat.crit_per_luk', 'Крит за удачу', '', '%', 0, 3, 0.05],
  ['stats', 'combat.crit_per_agi', 'Крит за ловкость', '', '%', 0, 3, 0.05],
  ['stats', 'combat.max_crit_chance', 'Предел крита', '', '%', 0, 100, 1],
  ['stats', 'combat.dodge_per_agi', 'Уклонение за ловкость', '', '%', 0, 3, 0.05],
  ['stats', 'combat.dodge_per_luk', 'Уклонение за удачу', '', '%', 0, 3, 0.05],
  ['stats', 'combat.rogue_dodge_bonus', 'Уклонение разбойника', 'сверх ловкости', '%', 0, 30, 1],
  ['stats', 'combat.max_dodge_chance', 'Предел уклонения', '', '%', 0, 100, 1],
  ['stats', 'combat.cha_miss_per_point', 'Промах за харизму', 'врага пугает твоя харизма', '%', 0, 2, 0.05],
  ['stats', 'combat.cha_miss_cap', 'Предел промаха', '', '%', 0, 100, 1],
  ['stats', 'combat.max_resist_reduction', 'Предел брони', 'сколько урона гасит максимум', 'доля', 0, 0.95, 0.05],
  ['stats', 'combat.poison_max_resist_reduction', 'Предел брони против яда', 'то же для удара разбойника', 'доля', 0, 0.95, 0.01],
  ['stats', 'combat.magic_max_resist_reduction', 'Предел защиты от магии', 'то же для удара мага', 'доля', 0, 0.95, 0.01],
  ['stats', 'combat.magic_dodge_share', 'Уклонение от магии', 'какая часть уклонения работает против мага', 'доля', 0, 1, 0.05],
  ['stats', 'item_balance.hp_base', 'Здоровье: база', '', '', 1, 500, 5],
  ['stats', 'item_balance.hp_per_vit', 'Здоровье за живучесть', '', '', 0, 30, 1],
  ['stats', 'item_balance.hp_per_end', 'Здоровье за выносливость', '', '', 0, 30, 1],

  ['stamina', 'stamina.max', 'Запас стамины', '', 'очков', 20, 1000, 10],
  ['stamina', 'stamina.regen_interval_minutes', 'Восполняется раз в', '', 'минут', 1, 120, 1],
  ['stamina', 'stamina.regen_rate', 'Очков за раз', '', 'очков', 1, 50, 1],
  ['stamina', 'stamina.pvp_cost', 'Бой на арене', '', 'очков', 1, 100, 1],
  ['stamina', 'stamina.dungeon_easy', 'Лёгкое подземелье', '', 'очков', 1, 100, 1],
  ['stamina', 'stamina.dungeon_normal', 'Обычное подземелье', '', 'очков', 1, 100, 1],
  ['stamina', 'stamina.dungeon_hard', 'Трудное подземелье', '', 'очков', 1, 100, 1],
  ['stamina', 'stamina.free_pvp_per_day', 'Бесплатных боёв в день', '', '', 0, 50, 1],
  ['stamina', 'gem_costs.stamina_refill_first_ever', 'Самое первое в жизни', 'один раз на аккаунт, 0 = выключено', 'гемов', 0, 1000, 5],
  ['stamina', 'gem_costs.stamina_refill', 'Первое восполнение', '', 'гемов', 1, 1000, 5],
  ['stamina', 'stamina_refill_dr.cost_multipliers/1', 'Второе дороже в', '', '×', 1, 20, 0.1],
  ['stamina', 'stamina_refill_dr.cost_multipliers/2', 'Третье дороже в', '', '×', 1, 20, 0.1],
  ['stamina', 'stamina_refill_dr.cost_multipliers/3', 'Четвёртое дороже в', '', '×', 1, 20, 0.1],
  ['stamina', 'stamina_refill_dr.daily_cap', 'Восполнений в день', '', '', 1, 10, 1],
  ['stamina', 'stamina_potion_dr.daily_cap', 'Зелий стамины в день', 'выпить, любого размера', '', 0, 10, 1],
  ['stamina', 'hp_regen.regen_interval_minutes', 'Здоровье растёт раз в', '', 'минут', 1, 120, 1],
  ['stamina', 'hp_regen.regen_rate', 'Здоровья за раз', 'от полного запаса', '%', 0.5, 100, 0.5],

  ['rewards', 'gold_rewards.pvp_win_base', 'Золото за победу', 'на первом уровне', 'золота', 0, 5000, 10],
  ['rewards', 'gold_rewards.pvp_loss_base', 'Золото за поражение', '', 'золота', 0, 5000, 10],
  ['rewards', 'xp_rewards.pvp_win_xp', 'Опыт за победу', '', 'опыта', 0, 5000, 10],
  ['rewards', 'xp_rewards.pvp_loss_xp', 'Опыт за поражение', '', 'опыта', 0, 5000, 10],
  ['rewards', 'first_win_bonus.gold_mult', 'Первая победа дня: золото', '', '×', 1, 10, 0.5],
  ['rewards', 'first_win_bonus.xp_mult', 'Первая победа дня: опыт', '', '×', 1, 10, 0.5],
  ['rewards', 'gold_rewards.revenge_multiplier', 'Месть', 'множитель золота', '×', 1, 5, 0.1],
  ['rewards', 'gold_rewards.defender_paid_per_day', 'Оплаченных защит в день', '', '', 0, 100, 1],
  ['rewards', 'gold_rewards.defender_reward_share', 'Доля защитника', '', 'доля', 0, 1, 0.01],
  ['rewards', 'gold_mine.rides_per_day', 'Заездов в шахте в день', 'на аккаунт, до 150 золота за заезд', '', 0, 5, 1],
  ['rewards', 'guest_bind.gift_gold', 'Подарок за привязку: золото', 'гостю, один раз на аккаунт', 'золота', 0, 20000, 50],
  ['rewards', 'guest_bind.gift_gems', 'Подарок за привязку: гемы', '', 'гемов', 0, 500, 5],
  ['rewards', 'guest_bind.invite_level', 'Предлагать привязку с уровня', 'игра сама показывает подарок', '', 1, 50, 1],
  ['rewards', 'guest_bind.wall_from_day', 'Стена для гостей с даты', 'ГГГГММДД, 0 выключает. Включать после выхода версии со стеной', '', 0, 20991231, 1],
  ['rewards', 'guest_bind.wall_level', 'Стена на уровне', 'дальше только с аккаунтом, подарка уже нет', '', 2, 50, 1],
  ['rewards', 'guest_bind.grace_days', 'Отсрочка старым гостям', 'с подарком', 'дней', 0, 60, 1],
  ['rewards', 'training_xp_dr.full_xp_clears', 'Этажей с полным опытом', 'в день, в подземельях', '', 0, 100, 1],
  ['rewards', 'training_xp_dr.half_xp_clears', 'Ещё этажей за половину', '', '', 0, 100, 1],
  ['rewards', 'training_xp_dr.floor_multiplier', 'Дальше опыт', 'доля от полного', 'доля', 0, 1, 0.05],
  ['rewards', 'dungeon_pay.first_floor', 'Первый босс подземелья платит', 'золото и опыт, от победы на арене его уровня', 'побед', 0, 3, 0.05],
  ['rewards', 'dungeon_pay.last_floor', 'Последний босс платит', 'между первым и последним ровная лесенка; зверь мира платит как последний', 'побед', 0, 3, 0.05],
  ['rewards', 'dungeon_laps.wake_wins', 'Разбудить подземелье: золото', 'в победах на арене', 'побед', 0, 100, 1],
  ['rewards', 'dungeon_laps.wake_gems', 'Разбудить подземелье: гемы', '', 'гемов', 1, 1000, 5],
  ['rewards', 'dungeon_laps.repeat_gold', 'Золото босса со второго круга', '', 'доля', 0, 1, 0.05],
  ['rewards', 'dungeon_laps.repeat_stamina', 'Энергия за босса со второго круга', 'первый круг оплачен входом', 'энергии', 0, 100, 1],
  ['rewards', 'dungeon_laps.pity_points', 'Трофей: прибавка за круг без него', '', '%', 0, 50, 1],
  ['rewards', 'dungeon_laps.chest_gold', 'Сундук без вещи: золото', 'от золота босса', 'доля', 0, 1, 0.05],
  ['rewards', 'dungeon_laps.find_coins', 'Спрятанные монеты', 'в победах на арене', 'побед', 0, 10, 0.05],
  ['rewards', 'dungeon_laps.find_purse', 'Спрятанный кошель', 'в победах на арене', 'побед', 0, 10, 0.05],
  ['rewards', 'dungeon_laps.find_gems', 'Спрятанный кристалл', 'один раз на аккаунт в каждом подземелье', 'гемов', 0, 100, 1],
  ['rewards', 'dungeon_laps.chest_two', 'Две вещи в сундуке', '', 'доля', 0, 1, 0.01],
  ['rewards', 'dungeon_laps.chest_two_final', 'Две вещи у последнего босса', '', 'доля', 0, 1, 0.01],

  ['upgrade', 'item_balance.upgrade_cost_base', 'Базовая цена', 'золото за +1', 'золота', 10, 10000, 10],
  ['upgrade', 'item_balance.upgrade_cost_exponent', 'Крутизна цены', '', '', 1, 3, 0.05],
  ...[6, 7, 8, 9, 10].map((n): Row => ['upgrade', `upgrade_chances/${n - 1}`, `Шанс на +${n}`, n === 6 ? 'до +5 всегда удача' : '', '%', 1, 100, 5]),
  ['upgrade', 'item_balance.upgrade_failure_downgrade_threshold', 'Откат, если вещь уже', 'неудача снимает уровень', '+', 1, 10, 1],
  ['upgrade', 'item_balance.upgrade_protection_gem_cost', 'Защита от отката', '', 'гемов', 1, 1000, 5],
  ['upgrade', 'item_balance.upgrade_move_share', 'Перенос заточки на другую вещь', 'доля цены переносимых уровней', 'доля', 0, 1, 0.05],
  ['upgrade', 'item_balance.upgrade_stat_bonus_per_level', 'Прибавка за уровень', 'к каждой характеристике вещи', '', 0, 20, 1],

  ['drop', 'drop_chances.pvp', 'Вещь за бой на арене', '', 'доля', 0, 1, 0.01],
  ['drop', 'drop_chances.dungeon_easy', 'Вещь за лёгкий этаж', '', 'доля', 0, 1, 0.01],
  ['drop', 'drop_chances.dungeon_normal', 'Вещь за обычный этаж', '', 'доля', 0, 1, 0.01],
  ['drop', 'drop_chances.dungeon_hard', 'Вещь за трудный этаж', '', 'доля', 0, 1, 0.01],
  ['drop', 'drop_chances.boss', 'Вещь с босса', '', 'доля', 0, 1, 0.01],
  ['drop', 'rarity_distribution.common', 'Обычная', 'вес редкости', '', 0, 100, 1],
  ['drop', 'rarity_distribution.uncommon', 'Необычная', 'вес редкости', '', 0, 100, 1],
  ['drop', 'rarity_distribution.rare', 'Редкая', 'вес редкости', '', 0, 100, 1],
  ['drop', 'rarity_distribution.epic', 'Эпическая', 'вес редкости', '', 0, 100, 1],
  ['drop', 'rarity_distribution.legendary', 'Легендарная', 'вес редкости', '', 0, 100, 1],
  ['drop', 'item_balance.luk_drop_bonus_per_point', 'Удача', 'прибавка к шансу за очко', 'доля', 0, 0.05, 0.001],
  ['drop', 'item_balance.drop_chance_cap', 'Предел шанса', '', 'доля', 0, 1, 0.01],

  ['ranks', 'elo.k_default', 'Шаг рейтинга', 'больше число, резче скачки', '', 1, 200, 1],
  ['ranks', 'elo.k_calibration', 'Шаг для новичка', '', '', 1, 200, 1],
  ['ranks', 'elo.calibration_games', 'Сколько боёв ты новичок', '', 'боёв', 0, 100, 1],
  ['ranks', 'elo.rated_per_rival_per_day', 'Боёв на рейтинг с одним соперником', 'в сутки. Дальше бой платит, а рейтинг стоит', '', 0, 100, 1],
  ['ranks', 'pvp_ranks.silver', 'Silver начинается с', '', '', 1, 20000, 50],
  ['ranks', 'pvp_ranks.gold', 'Gold начинается с', '', '', 1, 20000, 50],
  ['ranks', 'pvp_ranks.platinum', 'Platinum начинается с', '', '', 1, 20000, 50],
  ['ranks', 'pvp_ranks.diamond', 'Diamond начинается с', '', '', 1, 20000, 50],
  ['ranks', 'pvp_ranks.master', 'Master начинается с', '', '', 1, 20000, 50],
  ['ranks', 'pvp_ranks.grandmaster', 'Grandmaster начинается с', '', '', 1, 20000, 50],
  ['ranks', 'matchmaking.level_range', 'Разница уровней', 'в обе стороны', 'уровней', 1, 50, 1],
  ['ranks', 'matchmaking.gear_score_tolerance', 'Разница в силе вещей', 'в обе стороны', 'доля', 0, 5, 0.05],

  ['mine', 'gem_costs.gold_mine_buy_slot', 'Новое место в шахте', '', 'гемов', 1, 5000, 5],
  ['mine', 'gem_costs.gold_mine_boost', 'Ускорение', 'удваивает добычу смены', 'гемов', 1, 500, 1],

  ['pass', 'gem_costs.battle_pass_premium', 'Премиум-дорожка', '', 'гемов', 1, 10000, 50],
  ['pass', 'battle_pass.bp_xp_per_pvp', 'Бой на арене', '', 'очков', 0, 1000, 5],
  ['pass', 'battle_pass.bp_xp_per_dungeon_floor', 'Этаж подземелья', '', 'очков', 0, 1000, 5],
  ['pass', 'battle_pass.bp_xp_per_quest', 'Задание дня', '', 'очков', 0, 1000, 5],
  ['pass', 'battle_pass.bp_xp_per_achievement', 'Достижение', '', 'очков', 0, 1000, 10],

  ['hero', 'inventory.expand_amount', 'Расширение даёт', '', 'мест', 1, 100, 1],
  ['hero', 'inventory.expand_cost_gold', 'Цена расширения', '', 'золота', 0, 1000000, 500],
  ['hero', 'inventory.max_expansions', 'Сколько раз можно', '', '', 0, 20, 1],
  ['hero', 'passives.points_per_level', 'Очков талантов за уровень', '', '', 0, 10, 1],
  ['hero', 'passives.max_passive_points', 'Предел очков талантов', '', '', 1, 200, 1],
  ['hero', 'passives.respec_gem_cost', 'Сброс талантов', '', 'гемов', 0, 5000, 5],
  ['hero', 'passives.free_respec_window_days', 'Бесплатный сброс раз в', '', 'дней', 1, 90, 1],
  ['hero', 'prestige.stat_points_per_level', 'Характеристик за уровень', '', 'очков', 0, 20, 1],
  ['hero', 'prestige.stat_bonus_per_prestige', 'Бонус престижа', 'ко всем характеристикам', 'доля', 0, 1, 0.01],

  ['price', 'consumable.price.stamina_potion_small', 'Малое зелье стамины', '', 'золота', 1, 1000000, 10],
  ['price', 'consumable.price.stamina_potion_medium', 'Среднее зелье стамины', '', 'золота', 1, 1000000, 10],
  ['price', 'consumable.price.stamina_potion_large', 'Большое зелье стамины', 'первое за день', 'золота', 1, 1000000, 50],
  ['price', 'consumable.price.stamina_potion_large_again', 'Большое зелье стамины ещё раз', 'каждое следующее в тот же день', 'золота', 1, 1000000, 50],
  ['price', 'consumable.price.health_potion_small', 'Малое зелье здоровья', '', 'золота', 1, 1000000, 10],
  ['price', 'consumable.price.health_potion_medium', 'Среднее зелье здоровья', '', 'золота', 1, 1000000, 10],
  ['price', 'consumable.price.health_potion_large', 'Большое зелье здоровья', '', 'золота', 1, 1000000, 10],
]

export const BALANCE_PARAMS: BalanceParam[] = ROWS.map(([group, id, title, hint, unit, min, max, step]) => {
  const [key, ...rest] = id.split('/')
  return { id, group, key, path: rest.map((p) => (/^\d+$/.test(p) ? Number(p) : p)), title, hint, unit, min, max, step }
})

export const PARAM_BY_ID = new Map(BALANCE_PARAMS.map((p) => [p.id, p]))
export const BALANCE_KEYS = [...new Set(BALANCE_PARAMS.map((p) => p.key))]

export function readPath(root: unknown, path: (string | number)[]): unknown {
  return path.reduce<unknown>((v, k) => (v && typeof v === 'object' ? (v as Record<string | number, unknown>)[k] : undefined), root)
}

/** Copy of `root` with one number replaced. */
export function writePath(root: unknown, path: (string | number)[], value: number): unknown {
  if (path.length === 0) return value
  const [head, ...rest] = path
  const copy = (Array.isArray(root) ? [...root] : { ...(root as object) }) as Record<string | number, unknown>
  copy[head] = writePath(copy[head], rest, value)
  return copy
}

/** The number the game uses right now: the database row when there is one, else the code. */
export function liveNumber(param: BalanceParam, rows: Record<string, unknown>): number {
  const fromRow = param.key in rows ? Number(readPath(rows[param.key], param.path)) : NaN
  if (Number.isFinite(fromRow)) return fromRow
  return Number(readPath(GAME_DEFAULTS[param.key], param.path))
}

/** Rules that need more than one number. Returns the reason a set cannot be saved. */
export function crossCheck(value: (id: string) => number): string | null {
  const tiers = ['silver', 'gold', 'platinum', 'diamond', 'master', 'grandmaster']
  for (let i = 1; i < tiers.length; i++) {
    if (value(`pvp_ranks.${tiers[i]}`) <= value(`pvp_ranks.${tiers[i - 1]}`)) {
      return `Порог ${tiers[i]} должен быть выше, чем ${tiers[i - 1]}.`
    }
  }
  const rarities = ['common', 'uncommon', 'rare', 'epic', 'legendary']
  if (rarities.reduce((sum, r) => sum + value(`rarity_distribution.${r}`), 0) <= 0) return 'Хотя бы у одной редкости вес должен быть больше нуля.'
  if (value('dice.focus_start') > value('dice.focus_max')) return 'Фокус в начале не может быть выше предела.'
  if (value('dice.set_face_cost') > value('dice.focus_max')) return 'Выбор грани дороже предела фокуса: его никто не сможет использовать.'
  return null
}

/** A generated key that is missing means the server stopped reading it. */
for (const p of BALANCE_PARAMS) {
  if (!Number.isFinite(Number(readPath(GAME_DEFAULTS[p.key], p.path)))) {
    throw new Error(`balance-schema: the game no longer reads "${p.id}"`)
  }
}
