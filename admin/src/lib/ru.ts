/** Everything the panel says in Russian about game data lives here. */

export const TZ = 'America/New_York'

export function fmt(n: number | null | undefined): string {
  if (n === null || n === undefined || Number.isNaN(n)) return '–'
  return (Math.round(n * 1000) / 1000).toLocaleString('ru-RU')
}

export function plural(n: number, one: string, few: string, many: string): string {
  const a = Math.abs(n) % 100
  const b = a % 10
  if (a > 10 && a < 20) return many
  if (b === 1) return one
  if (b > 1 && b < 5) return few
  return many
}

export const count = (n: number, one: string, few: string, many: string) => `${fmt(n)} ${plural(n, one, few, many)}`

const dayKey = (d: Date) => d.toLocaleDateString('en-CA', { timeZone: TZ })

/** «сегодня», «вчера», «12.12» or «12.12.2025». Florida days, like every daily number here. */
export function dayLabel(value: Date | string | null | undefined): string {
  if (!value) return '–'
  const d = new Date(value)
  const now = new Date()
  if (dayKey(d) === dayKey(now)) return 'сегодня'
  if (dayKey(d) === dayKey(new Date(now.getTime() - 86_400_000))) return 'вчера'
  const sameYear = d.toLocaleDateString('ru-RU', { timeZone: TZ, year: 'numeric' }) === now.toLocaleDateString('ru-RU', { timeZone: TZ, year: 'numeric' })
  return d.toLocaleDateString('ru-RU', { timeZone: TZ, day: '2-digit', month: '2-digit', ...(sameYear ? {} : { year: 'numeric' }) })
}

export function dateTime(value: Date | string | null | undefined): string {
  if (!value) return '–'
  return new Date(value).toLocaleString('ru-RU', { timeZone: TZ, day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' })
}

export const CLASS_RU: Record<string, { name: string; icon: string }> = {
  warrior: { name: 'Воин', icon: 'class-arms-warrior' },
  rogue: { name: 'Разбойник', icon: 'class-arms-rogue' },
  mage: { name: 'Маг', icon: 'class-arms-mage' },
  tank: { name: 'Танк', icon: 'class-arms-tank' },
}
export const ORIGIN_RU: Record<string, string> = { human: 'человек', orc: 'орк', skeleton: 'скелет', demon: 'демон', dogfolk: 'псолюд' }
export const RARITY_RU: Record<string, { name: string; color: string }> = {
  common: { name: 'Обычная', color: '#c2c2c2' },
  uncommon: { name: 'Необычная', color: '#6fd86f' },
  rare: { name: 'Редкая', color: '#8fb0ff' },
  epic: { name: 'Эпическая', color: '#c98bf2' },
  legendary: { name: 'Легендарная', color: '#ffc93d' },
}
export const AUTH_RU: Record<string, string> = { anonymous: 'гость', guest: 'гость', apple: 'Apple', google: 'Google', email: 'почта', bot: 'бот' }

export const SCREEN_RU: Record<string, string> = {
  hub: 'Город', arena: 'Арена', hero: 'Герой', dungeonRoom: 'Комната босса', dungeonTrail: 'Карта подземелья', dungeonMap: 'Карта подземелий',
  dungeonSelect: 'Выбор подземелья', dungeonRush: 'Спуск', dailyQuests: 'Задания дня', shop: 'Магазин', appearanceEditor: 'Внешность',
  leaderboard: 'Ранги', achievements: 'Достижения', battlePass: 'Battle Pass', guildHall: 'Гильдия', guildHallMessage: 'Письмо другу',
  goldMine: 'Шахта', tavern: 'Таверна', blackMarket: 'Чёрный рынок', inbox: 'Почта', stash: 'Сундук', settings: 'Настройки',
  currencyPurchase: 'Покупка гемов', interactiveBattle: 'Бой на костях', combat: 'Бой', combatResult: 'Итог боя', tutorial: 'Обучение',
  characterSelect: 'Выбор героя', loreIntro: 'Вступление', auth: 'Вход', sessionSummary: 'Итоги дня', characterProfile: 'Чужой герой',
  buyStatPoints: 'Покупка характеристик', game: 'Запуск игры', talents: 'Таланты', runes: 'Руны',
}

export const ACTION_RU: Record<string, string> = {
  batch_update_balance: 'Баланс изменён',
  revert_balance: 'Баланс возвращён',
  reset_balance_defaults: 'Баланс сброшен к коду',
  update_config: 'Настройка изменена',
  update_config_batch: 'Настройки записаны',
  seed_config_defaults: 'Залиты стандартные настройки',
  delete_config: 'Настройка сброшена к коду',
  update_hub_layout: 'Раскладка города',
  update_dungeon_map_layout: 'Раскладка подземелий',
  create_config_snapshot: 'Снимок настроек',
  delete_config_snapshot: 'Снимок удалён',
  restore_config_snapshot: 'Настройки восстановлены',
  'feature_flag.toggle': 'Флаг переключён',
  'feature_flag.create': 'Флаг создан',
  'feature_flag.update': 'Флаг изменён',
  'feature_flag.delete': 'Флаг удалён',
  kill_switch: 'Рубильник',
  grant_reward: 'Награда игроку',
  grant_gold: 'Выдано золото',
  grant_gems: 'Выданы гемы',
  grant_item: 'Выдана вещь',
  reset_inventory: 'Сумка очищена',
  mark_own: 'Свой аккаунт',
  ban_player: 'Игрок заблокирован',
  unban_player: 'Игрок разблокирован',
  send_mail: 'Письмо отправлено',
  delete_mail: 'Письмо удалено',
  support_answer: 'Ответ поддержки',
  support_close: 'Письмо в поддержку закрыто',
  report_dismiss: 'Жалоба отклонена',
  report_warn: 'Предупреждение игроку',
  report_ban: 'Блокировка по жалобе',
  seed_quest_definitions: 'Залиты стандартные задания',
}
