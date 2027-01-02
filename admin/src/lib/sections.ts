/** One map of the panel: the sidebar, the section tabs and the search all read it. */
export interface SectionTab { label: string; href: string }
export interface Section { label: string; icon: string; tabs: SectionTab[] }

export const SECTIONS: Section[] = [
  { label: 'Город', icon: 'icon-map', tabs: [{ label: 'Город', href: '/' }] },
  { label: 'Игроки', icon: 'icon-guild', tabs: [
    { label: 'Все игроки', href: '/players' },
    { label: 'Лента игрока', href: '/trail' },
    { label: 'Друзья и вызовы', href: '/social' },
    { label: 'Поддержка', href: '/support' },
    { label: 'Жалобы', href: '/moderation' },
    { label: 'Приглашения', href: '/referrals' },
  ] },
  { label: 'Путь новичка', icon: 'icon-training', tabs: [
    { label: 'Путь и возвраты', href: '/journey' },
    { label: 'Где застревают', href: '/stuck' },
    { label: 'События аналитики', href: '/analytics' },
  ] },
  { label: 'Баланс', icon: 'icon-balance', tabs: [
    { label: 'Числа игры', href: '/balance' },
    { label: 'Сила вещей', href: '/item-balance' },
    { label: 'Все ключи', href: '/config' },
    { label: 'Снимки настроек', href: '/snapshots' },
  ] },
  { label: 'Экономика', icon: 'icon-gold', tabs: [
    { label: 'Золото и гемы', href: '/economy' },
    { label: 'Зелья', href: '/consumables' },
  ] },
  { label: 'Бои', icon: 'icon-fights', tabs: [
    { label: 'Обзор', href: '/fights' },
    { label: 'Журнал боёв', href: '/matches' },
    { label: 'Подбор', href: '/matchmaking' },
    { label: 'Подземелья', href: '/dungeons' },
    { label: 'Карта подземелий', href: '/dungeon-map' },
  ] },
  { label: 'Вещи и руны', icon: 'icon-chest', tabs: [
    { label: 'Вещи', href: '/items' },
    { label: 'Руны', href: '/runes' },
    { label: 'Таланты', href: '/passives' },
    { label: 'Достижения', href: '/achievements' },
    { label: 'Залы и рамки', href: '/looks' },
    { label: 'Скины', href: '/appearances' },
    { label: 'Картинки', href: '/assets' },
  ] },
  { label: 'Сезон и задания', icon: 'icon-medal', tabs: [
    { label: 'Обзор и рубильники', href: '/live' },
    { label: 'Сезоны', href: '/seasons' },
    { label: 'Battle Pass', href: '/battle-pass' },
    { label: 'Задания дня', href: '/quests' },
    { label: 'Награды за вход', href: '/daily-login' },
  ] },
  { label: 'Почта и события', icon: 'npc-herald-face', tabs: [
    { label: 'Почта', href: '/mail' },
    { label: 'События', href: '/events' },
    { label: 'Push', href: '/push' },
  ] },
  { label: 'Магазин', icon: 'icon-gems', tabs: [
    { label: 'Витрина', href: '/store' },
    { label: 'Все товары', href: '/iap-products' },
    { label: 'Акции', href: '/offers' },
  ] },
  { label: 'Здоровье', icon: 'icon-potion', tabs: [
    { label: 'Состояние', href: '/health' },
    { label: 'Автотесты', href: '/tests' },
    { label: 'Таблицы базы', href: '/tables' },
  ] },
  { label: 'Журнал и доступ', icon: 'icon-protection-scroll', tabs: [
    { label: 'Журнал', href: '/journal' },
    { label: 'Доступ', href: '/settings' },
    { label: 'Дизайн-система', href: '/design-system' },
  ] },
]

export function tabMatches(href: string, pathname: string) {
  return href === '/' ? pathname === '/' : pathname === href || pathname.startsWith(`${href}/`)
}

export function sectionFor(pathname: string): Section | undefined {
  return SECTIONS.find((s) => s.tabs.some((t) => tabMatches(t.href, pathname)))
}
