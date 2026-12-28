import Link from 'next/link'
import { prisma } from '@/lib/prisma'
import { getBalanceState } from '@/actions/balance'
import { GAME_FACTS } from '@/lib/balance-schema'
import { getPulse, getRealPlayerIds } from '@/lib/stats'
import { count, fmt } from '@/lib/ru'
import { Block } from '@/components/hx/page'
import { Banner } from '@/components/hx/banner'
import { Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Магазин' }

interface Product { gems: number; gold: number; price: number; oneTime?: boolean; enabled?: boolean; items?: { type: string; quantity: number }[]; subscription?: { durationDays: number; monthlyGems: number } }
const NAMES: Record<string, [string, string]> = {
  gems_small: ['Горсть гемов', 'reward-art-gems-few'], gems_medium: ['Мешочек гемов', 'reward-art-gems-few'], gems_large: ['Сундучок гемов', 'reward-art-gems-heap'], gems_huge: ['Сундук гемов', 'reward-art-gems-heap'], gems_mega: ['Гора гемов', 'reward-art-gems-heap'],
  starter_bundle: ['Стартовый набор', 'reward-art-gold-purse'], adventurer_bundle_I: ['Набор искателя I', 'reward-art-gold-purse'], adventurer_bundle_II: ['Набор искателя II', 'reward-art-gold-heap'], adventurer_bundle_III: ['Набор искателя III', 'reward-art-gold-heap'],
  monthly_gem_card: ['Карта гемов', 'icon-gems'], premium_pass_monthly: ['Premium Pass', 'icon-medal'],
}
const EXTRA: Record<string, [string, string, string]> = { protection_scroll: ['свиток защиты', 'свитка защиты', 'свитков защиты'], legendary_shard: ['осколок', 'осколка', 'осколков'] }

function contents(id: string, p: Product) {
  if (id === 'monthly_gem_card') { const c = GAME_FACTS.gemCard; return `${fmt(c.INSTANT_GEMS)} гемов сразу и по ${fmt(c.DAILY_GEMS)} в день, ${c.DAYS} дней` }
  if (p.subscription) return `${fmt(p.subscription.monthlyGems)} гемов в месяц и бонусы к золоту и опыту`
  return [p.gems && `${fmt(p.gems)} гемов`, p.gold && `${fmt(p.gold)} золота`, ...(p.items ?? []).map((i) => EXTRA[i.type] ? count(i.quantity, ...EXTRA[i.type]) : i.type), p.oneTime && 'один раз'].filter(Boolean).join(', ')
}

export default async function StorePage() {
  await requireAdmin()
  const [{ values }, pulse, sold] = await Promise.all([getBalanceState(), getPulse(), prisma.iapTransaction.groupBy({ by: ['productId'], where: { status: 'verified', userId: { in: await getRealPlayerIds() } }, _count: { _all: true } })])
  const products = Object.entries(GAME_FACTS.iap as Record<string, Product>).filter(([, p]) => p.enabled !== false)
  const soldOf = (id: string) => sold.filter((s) => s.productId === id || s.productId.endsWith(`.${id}`)).reduce((a, s) => a + s._count._all, 0)
  const refill = [1, ...[1, 2, 3].map((i) => values[`stamina_refill_dr.cost_multipliers/${i}`])].slice(0, values['stamina_refill_dr.daily_cap']).map((m) => fmt(Math.ceil(values['gem_costs.stamina_refill'] * m)))
  const cosmetic = [...GAME_FACTS.halls, ...GAME_FACTS.frames].map((x) => x.source as { currency?: string; price?: number }).filter((s) => s.currency === 'gems').map((s) => s.price ?? 0)
  const sinks: [string, string, string?][] = [
    ['Премиум-дорожка Battle Pass', fmt(values['gem_costs.battle_pass_premium']), 'pass'],
    ['Восполнить стамину', refill.join(', '), 'stamina'],
    ['Место в шахте', fmt(values['gem_costs.gold_mine_buy_slot']), 'mine'],
    ['Ускорить шахту', fmt(values['gem_costs.gold_mine_boost']), 'mine'],
    ['Защита при заточке', fmt(values['item_balance.upgrade_protection_gem_cost']), 'upgrade'],
    ['Сбросить таланты', fmt(values['passives.respec_gem_cost']), 'hero'],
    [`Очко характеристик, ${GAME_FACTS.statPurchase.DAILY_LIMIT} в день`, GAME_FACTS.statPurchase.ESCALATION.join(', ')],
    ['Четвёртое гнездо талантов', fmt(GAME_FACTS.passives.PREMIUM_ACTIVE_SLOT_GEM_COST)],
    ['Залы и рамки', `${fmt(Math.min(...cosmetic))} – ${fmt(Math.max(...cosmetic))}`],
  ]

  return (
    <>
      <Banner scene="bg-shop" title={pulse.purchases === 0 ? 'Пока никто ничего не купил' : `Куплено за деньги: ${fmt(pulse.purchases)}`} note={`Оплату открывали ${count(pulse.iapStarted, 'раз', 'раза', 'раз')}. Цены ниже в долларах США, в других странах их считает Apple.`} />
      <Block title="За деньги" action={<Link href="/iap-products" className="hx-btn">Весь список</Link>}>
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(230px,1fr))] gap-3.5">
          {products.map(([id, p]) => (
            <li key={id} className="flex flex-col rounded-lg border border-border bg-card p-4"><Sprite name={NAMES[id]?.[1] ?? 'icon-gems'} size={76} /><div className="hx-n mt-2 text-xl">{NAMES[id]?.[0] ?? id}</div><p className="flex-1 text-parchment">{contents(id, p)}</p><div className="mt-2 flex items-baseline justify-between"><span className="hx-n text-[1.375rem] text-gold">${p.price}</span><span className="text-sm text-muted-foreground">{soldOf(id) ? `купили ${soldOf(id)}` : 'не покупали'}</span></div></li>
          ))}
        </ul>
      </Block>
      <Block title="На что тратят гемы">
        <ul className="grid gap-x-10 md:grid-cols-2">
          {sinks.map(([title, value, group]) => (
            <li key={title} className="flex items-baseline justify-between gap-4 border-b border-border py-2.5"><span>{group ? <Link href={`/balance?group=${group}`} className="underline decoration-iron underline-offset-4 hover:text-primary">{title}</Link> : title}</span><span className="hx-n text-lg text-gem">{value}</span></li>
          ))}
        </ul>
        <p className="mt-3 text-sm text-muted-foreground">Подчёркнутое меняется в балансе, остальное лежит в коде.</p>
      </Block>
    </>
  )
}
