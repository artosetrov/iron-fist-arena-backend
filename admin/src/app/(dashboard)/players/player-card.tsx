'use client'

import { useState, useTransition } from 'react'
import Link from 'next/link'
import { banPlayer, markOwnAccount, resetInventory, sendReward, unbanPlayer } from '@/actions/players'
import { useToast } from '@/components/ui/toast'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { hasSprite, Sprite } from '@/components/hx/sprite'
import { AUTH_RU, CLASS_RU, ORIGIN_RU, RARITY_RU, count, dateTime, dayLabel, fmt } from '@/lib/ru'

interface Gear { id: string; upgradeLevel: number; durability: number; maxDurability: number; item: { itemName: string; rarity: string; itemLevel: number; imageKey: string | null; catalogId: string } }
interface Hero {
  id: string; characterName: string; class: string; origin: string; level: number; prestigeLevel: number; pvpRating: number; pvpWins: number; pvpLosses: number; gearScore: number; heroHall: string | null
  str: number; agi: number; vit: number; end: number; int: number; wis: number; luk: number; cha: number
  currentStamina: number; maxStamina: number; maxHp: number; armor: number; magicResist: number
  _count: { equipment: number }; equipment: Gear[]
}
interface Player { id: string; email: string | null; username: string | null; authProvider: string | null; gold: number; gems: number; role: string; isBanned: boolean; banReason: string | null; createdAt: string; premiumUntil: string | null; characters: Hero[] }
interface Fight { id: string; winnerId: string | null; player1Id: string; opponentType: string | null; status: string | null; goldReward: number; xpReward: number; turnsTaken: number; playedAt: string; bossKey: string | null; player2: { characterName: string } | null }
interface Purchase { id: string; productId: string; status: string; createdAt: string }

const STATS: [keyof Hero, string][] = [['str', 'Сила'], ['agi', 'Ловкость'], ['vit', 'Живучесть'], ['end', 'Выносливость'], ['int', 'Интеллект'], ['wis', 'Мудрость'], ['luk', 'Удача'], ['cha', 'Харизма']]
/** Halls a hero reaches by level (backend hero-halls.ts); a worn hall wins. */
const levelHall = (level: number) => (level >= 40 ? 'hoard' : level >= 30 ? 'throne' : level >= 20 ? 'war-chamber' : level >= 10 ? 'barracks' : 'cell')
const OPPONENT: Record<string, string> = { pvp: 'арена', bot: 'бой с ботом', dungeon_boss: 'босс', dungeon_rush: 'Спуск', descent: 'Спуск' }

export function PlayerCard({ player, fights, purchases, own, canGrant }: { player: Player; fights: Fight[]; purchases: Purchase[]; own: boolean; canGrant: boolean }) {
  const { toast } = useToast()
  const [heroId, setHeroId] = useState(player.characters[0]?.id ?? '')
  const [sheet, setSheet] = useState<'' | 'grant' | 'ban' | 'reset'>('')
  const [gold, setGold] = useState('')
  const [gems, setGems] = useState('')
  const [reason, setReason] = useState('')
  const [note, setNote] = useState('')
  const [error, setError] = useState('')
  const [pending, start] = useTransition()
  const hero = player.characters.find((h) => h.id === heroId)
  const name = hero?.characterName ?? player.username ?? player.email ?? 'Без имени'
  const wins = player.characters.reduce((a, h) => a + h.pvpWins, 0)

  const open = (what: typeof sheet) => { setSheet(what); setError(''); setReason(''); setNote(''); setGold(''); setGems('') }

  function grant() {
    if (!hero) return
    start(async () => {
      const res = await sendReward({ characterId: hero.id, gold: Number(gold || 0), gems: Number(gems || 0), reason, note })
      if (!res.ok) return setError(res.error)
      setSheet('')
      toast(`Награда ушла письмом герою ${hero.characterName}. Запись есть в журнале.`, 'success')
    })
  }
  function run(action: () => Promise<unknown>, done: string) {
    start(async () => {
      try { await action(); setSheet(''); toast(done, 'success') } catch { setError('Не получилось. Обнови страницу и попробуй ещё раз.') }
    })
  }

  function mark() {
    start(async () => {
      const res = await markOwnAccount(player.id, !own)
      toast(res.ok ? (own ? 'Аккаунт снова в статистике.' : 'Аккаунт больше не считается в статистике.') : res.error, res.ok ? 'success' : 'error')
    })
  }

  return (
    <article className="overflow-hidden rounded-[10px] border border-edge bg-card">
      <div className="flex items-center gap-4 border-b border-edge bg-well">
        <Sprite sheet="hall" name={hero ? (hero.heroHall ?? levelHall(hero.level)) : 'cell'} className="aspect-[5/8] w-[88px] sm:w-[118px]" />
        <div className="min-w-0 flex-1 py-3 pr-4">
          <Sprite name={hero ? CLASS_RU[hero.class].icon : 'rune-socket-empty'} size={56} />
          <h2 className="hx-n mt-1.5 truncate text-[1.75rem] font-medium leading-tight">{name}</h2>
          <p className="text-parchment">{hero ? `${CLASS_RU[hero.class].name}, ${ORIGIN_RU[hero.origin]}, ${hero.level} ур.` : 'Героя нет'}</p>
          <p className="truncate text-sm text-muted-foreground">Вход: {AUTH_RU[player.authProvider ?? 'guest'] ?? player.authProvider}, с нами с {dayLabel(player.createdAt)}{player.email ? `, ${player.email}` : ''}</p>
        </div>
      </div>

      <div className="flex flex-col gap-6 p-4 sm:p-5">
        {player.isBanned && <p className="rounded-md bg-[#3b1813] px-3 py-2.5 text-danger">Заблокирован: {player.banReason ?? 'причина не записана'}</p>}
        {own && <p className="rounded-md bg-secondary px-3 py-2.5 text-parchment">Свой или тестовый аккаунт. В цифрах панели его нет. В игре он обычный игрок, только тестовые покупки работают у него всегда.</p>}
        <div className="flex flex-wrap gap-2">
          <button type="button" className="hx-btn hx-btn-gold" disabled={!hero || !canGrant} onClick={() => open('grant')}>Выдать награду</button>
          <Link href={`/trail?id=${encodeURIComponent(player.id)}`} className="hx-btn">Лента</Link>
          {hero && <Link href={`/mail?to=${hero.id}&name=${encodeURIComponent(hero.characterName)}`} className="hx-btn">Написать</Link>}
          {canGrant && player.authProvider !== 'bot' && <button type="button" className="hx-btn" disabled={pending} onClick={mark}>{own ? 'Считать в статистике' : 'Не считать в статистике'}</button>}
          {player.isBanned
            ? <button type="button" className="hx-btn" disabled={pending} onClick={() => run(() => unbanPlayer(player.id), 'Игрок разблокирован')}>Разблокировать</button>
            : player.role === 'player' && <button type="button" className="hx-btn text-danger" onClick={() => open('ban')}>Заблокировать</button>}
        </div>

        <dl className="grid grid-cols-2 gap-3.5 sm:grid-cols-4">
          {([['icon-gold', player.gold, 'золота'], ['icon-gems', player.gems, 'гемов'], ['icon-pvp-rating', hero?.pvpRating, 'рейтинг'], ['icon-wins', wins, 'побед']] as const).map(([icon, value, label]) => (
            <div key={label} className="flex items-center gap-2.5"><Sprite name={icon} size={34} /><div className="flex flex-col-reverse"><dt className="text-sm text-muted-foreground">{label}</dt><dd className="hx-n text-[1.375rem] leading-tight">{fmt(value)}</dd></div></div>
          ))}
        </dl>

        <section>
          <h3 className="mb-1.5 font-semibold">Герои</h3>
          {player.characters.length === 0 && <p className="text-muted-foreground">Героя так и не создал. Завёл аккаунт и ушёл.</p>}
          {player.characters.map((h) => (
            <button key={h.id} type="button" onClick={() => setHeroId(h.id)} aria-pressed={h.id === heroId} className={`flex w-full flex-wrap items-center gap-x-3 gap-y-1 border-b border-border px-1.5 py-2 text-left ${h.id === heroId ? 'bg-accent' : 'hover:bg-muted'}`}>
              <Sprite name={CLASS_RU[h.class].icon} size={32} />
              <span className="min-w-[130px] flex-1">{h.characterName}</span>
              <span className="hx-n">{h.level} ур.{h.prestigeLevel > 0 && `, престиж ${h.prestigeLevel}`}</span>
              <span className="text-sm text-muted-foreground">рейтинг {h.pvpRating}, победы {h.pvpWins}, поражения {h.pvpLosses}</span>
            </button>
          ))}
        </section>

        {hero && (
          <section>
            <h3 className="mb-2 font-semibold">Надето: {hero.characterName}</h3>
            {hero.equipment.length === 0 && <p className="text-muted-foreground">Ничего. В сумке {count(hero._count.equipment, 'вещь', 'вещи', 'вещей')}.</p>}
            <ul className="flex flex-wrap gap-2.5">
              {hero.equipment.map((g) => {
                const art = [g.item.imageKey, g.item.catalogId].find((k) => k && hasSprite('icon', k))
                return (
                  <li key={g.id} className="w-[104px]">
                    <div className="grid h-[72px] place-items-center rounded-md border bg-well" style={{ borderColor: RARITY_RU[g.item.rarity]?.color }}>
                      <Sprite name={art ?? 'icon-backpack'} size={56} style={art ? undefined : { opacity: 0.45 }} />
                    </div>
                    <div className="mt-1 text-sm leading-snug">{g.item.itemName}{g.upgradeLevel > 0 && ` +${g.upgradeLevel}`}</div>
                    <div className={`text-sm ${g.durability < 20 ? 'text-danger' : 'text-muted-foreground'}`}>{g.item.itemLevel} ур., {g.durability}/{g.maxDurability}</div>
                  </li>
                )
              })}
            </ul>
            <dl className="mt-4 grid grid-cols-2 gap-x-5 sm:grid-cols-4">
              {STATS.map(([k, label]) => <div key={k} className="flex justify-between border-b border-border py-1"><dt className="text-muted-foreground">{label}</dt><dd className="hx-n">{fmt(hero[k] as number)}</dd></div>)}
            </dl>
            <p className="mt-2 text-sm text-muted-foreground">Здоровье {fmt(hero.maxHp)}, броня {fmt(hero.armor)}, защита от магии {fmt(hero.magicResist)}, стамина {hero.currentStamina} из {hero.maxStamina}, в сумке {count(hero._count.equipment, 'вещь', 'вещи', 'вещей')}.</p>
          </section>
        )}

        <section>
          <h3 className="mb-1 font-semibold">Последние бои</h3>
          {fights.length === 0 ? <p className="text-muted-foreground">Ни разу не дрался.</p> : (
            <ul>
              {fights.map((f) => {
                const result = f.status !== 'completed' ? ['не закончен', 'text-warning'] : f.winnerId === f.player1Id ? ['победа', 'text-success'] : ['поражение', 'text-danger']
                return (
                  <li key={f.id} className="flex flex-wrap items-baseline gap-x-3 border-b border-border py-2">
                    <span className={`w-24 ${result[1]}`}>{result[0]}</span>
                    <span className="min-w-[140px] flex-1">{OPPONENT[f.opponentType ?? 'pvp'] ?? f.opponentType}{f.player2 && `, ${f.player2.characterName}`}</span>
                    <span className="hx-n">+{fmt(f.goldReward)} зол., +{fmt(f.xpReward)} оп.</span>
                    <span className="text-sm text-muted-foreground">{dateTime(f.playedAt)}</span>
                  </li>
                )
              })}
            </ul>
          )}
        </section>

        <section>
          <h3 className="mb-1 font-semibold">Покупки за деньги</h3>
          {purchases.length === 0 ? <p className="text-muted-foreground">Не было.</p> : purchases.map((p) => <p key={p.id} className="border-b border-border py-2">{p.productId}, {p.status === 'verified' ? 'оплачено' : p.status}, {dateTime(p.createdAt)}</p>)}
        </section>
        {hero && canGrant && hero._count.equipment > 0 && <button type="button" className="self-start text-sm text-muted-foreground underline underline-offset-4 hover:text-danger" onClick={() => open('reset')}>Очистить сумку героя</button>}
      </div>

      <Dialog open={!!sheet} onOpenChange={(v) => { if (!v) setSheet('') }}>
        <DialogContent>
          {sheet === 'grant' && hero && (
            <>
              <DialogTitle className="hx-h2">Награда для {hero.characterName}</DialogTitle>
              <DialogDescription>Придёт письмом в игре. Игрок заберёт её сам.</DialogDescription>
              <div className="grid grid-cols-2 gap-3">
                <label>Золото, до 10 000<input type="number" inputMode="numeric" min={0} max={10000} value={gold} onChange={(e) => setGold(e.target.value)} className="hx-input mt-1" placeholder="0" /></label>
                <label>Гемы, до 500<input type="number" inputMode="numeric" min={0} max={500} value={gems} onChange={(e) => setGems(e.target.value)} className="hx-input mt-1" placeholder="0" /></label>
              </div>
              <label>Письмо игроку, по-английски<textarea value={note} onChange={(e) => setNote(e.target.value)} rows={2} className="hx-input mt-1" placeholder="A gift from the Skargath team. Thank you for playing!" /></label>
              <label>За что, для журнала<input value={reason} onChange={(e) => setReason(e.target.value)} className="hx-input mt-1" placeholder="Например: бой завис, вернули награду" /></label>
              <p className="text-parchment">После получения: {fmt(player.gold + Number(gold || 0))} золота, {fmt(player.gems + Number(gems || 0))} гемов</p>
              {error && <p role="alert" className="text-danger">{error}</p>}
              <button type="button" className="hx-btn hx-btn-gold" disabled={pending} onClick={grant}>{pending ? 'Отправляю…' : 'Отправить награду'}</button>
            </>
          )}
          {sheet === 'ban' && (
            <>
              <DialogTitle className="hx-h2">Заблокировать {name}?</DialogTitle>
              <DialogDescription>Игрок не сможет войти, пока ты его не разблокируешь. Герои и вещи останутся.</DialogDescription>
              <label>Причина<input value={reason} onChange={(e) => setReason(e.target.value)} className="hx-input mt-1" /></label>
              {error && <p role="alert" className="text-danger">{error}</p>}
              <button type="button" className="hx-btn hx-btn-red" disabled={pending} onClick={() => reason.trim() ? run(() => banPlayer(player.id, reason), 'Игрок заблокирован') : setError('Напиши причину.')}>Заблокировать</button>
            </>
          )}
          {sheet === 'reset' && hero && (
            <>
              <DialogTitle className="hx-h2">Удалить все вещи героя {hero.characterName}?</DialogTitle>
              <DialogDescription>Исчезнут {count(hero._count.equipment, 'вещь', 'вещи', 'вещей')}, и надетые тоже. Вернуть их нельзя.</DialogDescription>
              <label>Напиши имя героя, чтобы подтвердить<input value={reason} onChange={(e) => setReason(e.target.value)} className="hx-input mt-1" /></label>
              {error && <p role="alert" className="text-danger">{error}</p>}
              <button type="button" className="hx-btn hx-btn-red" disabled={pending || reason.trim() !== hero.characterName} onClick={() => run(() => resetInventory(hero.id), 'Сумка очищена')}>Удалить вещи</button>
            </>
          )}
        </DialogContent>
      </Dialog>
    </article>
  )
}
