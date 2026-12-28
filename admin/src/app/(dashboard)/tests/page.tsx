import { getCi, type Check, type CommitRun, type Verdict } from '@/lib/ci'
import { TZ, count, dateTime, fmt } from '@/lib/ru'
import { Block, Figures, PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Автотесты' }

/** Word, colour of the word, colour of the card behind it, mark for the history table. */
const TONE: Record<Verdict, [string, string, string, string]> = {
  pass: ['Прошла', '#8fd6a4', '#17231b', '✓'],
  fail: ['Упала', '#ff9d8e', '#3b1813', '✕'],
  running: ['Идёт', '#f0c060', '#2e2414', '…'],
  queued: ['В очереди', '#f0c060', '#2e2414', '…'],
  cancelled: ['Отменена', '#b5a488', '#1a1715', '–'],
  skipped: ['Пропущена', '#b5a488', '#1a1715', '·'],
}

/** Russian name and the short one for a column head. A check that is not listed keeps its own name. */
const NAMES: Record<string, [string, string]> = {
  'Backend Build & Test': ['Сервер: тесты и сборка', 'Сервер'],
  'Admin Build': ['Админка: сборка', 'Админка'],
  'Prisma Schema & Migration Drift Check': ['База: схема и миграции сходятся', 'База'],
  'PvP Ladder Parity Check': ['Лестница PvP одна в игре, на сервере и здесь', 'Лестница'],
  'Victory Fanfare Only Where Something Is Won': ['Фанфары только там, где победа', 'Фанфары'],
  'Every Game Is Explained In The Book': ['Каждая игра описана в Книге', 'Книга'],
  'Living Dungeons Play Through': ['Живые подземелья проходятся до конца', 'Подземелья'],
  'Lettering Fits Its Plates': ['Надписи влезают в таблички', 'Надписи'],
  'iOS Release Config Preflight': ['iOS: настройки релиза', 'Релиз'],
  'iOS Build (compile only)': ['iOS: приложение собирается', 'iOS'],
  'Tracked Secret Scan': ['В репозитории нет секретов', 'Секреты'],
  'CI - Build Check': ['Все проверки сборки разом', 'Сборка'],
}
const ORDER = Object.keys(NAMES)
/** Known checks in the order above, new ones after them. */
const rank = (name: string) => ORDER.indexOf(name) + 1 || 99
/** What needs a look comes first. */
const WORRY: Verdict[] = ['fail', 'running', 'queued', 'cancelled', 'skipped', 'pass']
const long = (name: string) => NAMES[name]?.[0] ?? name
const short = (name: string) => NAMES[name]?.[1] ?? name

const HEAD: Record<Verdict, string> = {
  pass: 'Всё зелёное',
  fail: 'Есть красное',
  running: 'Идёт прогон',
  queued: 'Идёт прогон',
  cancelled: 'Красного нет, но не всё отработало',
  skipped: 'Проверок не было',
}

function took(seconds: number | null): string {
  if (seconds === null) return ''
  return seconds < 60 ? `${fmt(seconds)} с` : `${fmt(Math.floor(seconds / 60))} мин ${fmt(seconds % 60)} с`
}

const mean = (values: number[]) => (values.length ? Math.round(values.reduce((sum, v) => sum + v, 0) / values.length) : null)

function ago(at: string): string {
  const minutes = Math.round((Date.now() - Date.parse(at)) / 60_000)
  if (minutes < 1) return 'только что'
  if (minutes < 60) return `${count(minutes, 'минуту', 'минуты', 'минут')} назад`
  if (minutes < 1440) return `${count(Math.round(minutes / 60), 'час', 'часа', 'часов')} назад`
  return dateTime(at)
}

/** How many commits back a check last passed. Null when it never did among those read. */
function lastPass(commits: CommitRun[], name: string): { back: number; commit: CommitRun } | null {
  const back = commits.findIndex((c) => c.checks.some((k) => k.name === name && k.verdict === 'pass'))
  return back < 0 ? null : { back, commit: commits[back] }
}

function note(check: Check, commits: CommitRun[]): string {
  if (check.verdict === 'pass') return check.seconds === null ? '' : `За ${took(check.seconds)}`
  const last = lastPass(commits, check.name)
  const since = last ? `Последний раз прошла ${count(last.back, 'коммит', 'коммита', 'коммитов')} назад, на ${last.commit.sha.slice(0, 7)}` : 'Среди прочитанных коммитов не прошла ни разу'
  if (check.verdict === 'cancelled') return `Не успела: пришёл следующий коммит или кончилось время. ${since}`
  if (check.verdict === 'fail') return `${check.seconds === null ? '' : `Упала через ${took(check.seconds)}. `}${since}`
  return since
}

const Mark = ({ verdict, label, href, small }: { verdict: Verdict; label: string; href: string | null; small?: boolean }) => {
  const [word, color, bg, mark] = TONE[verdict]
  const box = <span className={`hx-n inline-flex items-center justify-center rounded-xs text-sm ${small ? 'size-6' : 'size-7'}`} style={{ color, background: bg, border: `1px solid ${color}55` }} title={`${label}: ${word.toLowerCase()}`} aria-label={`${label}: ${word.toLowerCase()}`}>{mark}</span>
  return href ? <a href={href} target="_blank" rel="noreferrer" className="inline-block hover:brightness-125">{box}</a> : box
}

export default async function TestsPage() {
  await requireAdmin()
  const ci = await getCi()

  if (!ci.ok) {
    const why = ci.reason === 'limit'
      ? `GitHub больше не отвечает: кончились запросы на этот час.${ci.resetAt ? ` Снова ответит в ${ci.resetAt.toLocaleTimeString('ru-RU', { timeZone: TZ, hour: '2-digit', minute: '2-digit' })}.` : ''}`
      : ci.reason === 'denied'
        ? 'GitHub не пустил к прогонам. Проверь ключ и доступ к репозиторию.'
        : 'GitHub не ответил. Обнови страницу через минуту.'
    return (
      <>
        <PageHead title="Нет данных" note={why} />
        {!ci.hasToken && <p className="max-w-[75ch] rounded-lg p-4 text-parchment" style={{ background: '#2e2414' }}>Ключа нет. Без него GitHub считает запросы всех сайтов на том же адресе и часто отказывает. Добавь в проект админки на Vercel переменную <code>CI_GITHUB_TOKEN</code> с ключом только на чтение.</p>}
      </>
    )
  }

  const head = ci.commits[0]
  if (!head) return <PageHead title="Проверок не было" note={`В ${ci.repo} на main ещё не было ни одного прогона.`} />

  const detailed = ci.commits.filter((c) => c.detailed)
  const names = [...new Set(detailed.flatMap((c) => c.checks.map((k) => k.name)))].sort((a, b) => rank(a) - rank(b))
  const headChecks = [...head.checks].sort((a, b) => WORRY.indexOf(a.verdict) - WORRY.indexOf(b.verdict) || rank(a.name) - rank(b.name))
  const red = head.checks.filter((c) => c.verdict === 'fail').length
  const going = head.checks.filter((c) => c.verdict === 'running' || c.verdict === 'queued').length
  const greenBack = ci.commits.findIndex((c) => c.verdict === 'pass')

  const steady = names.map((name) => {
    const runs = detailed.flatMap((c) => c.checks.filter((k) => k.name === name))
    const passed = runs.filter((k) => k.verdict === 'pass')
    return { name, passed: passed.length, failed: runs.filter((k) => k.verdict === 'fail').length, cancelled: runs.filter((k) => k.verdict === 'cancelled').length, mean: mean(passed.flatMap((k) => (k.seconds === null ? [] : [k.seconds]))) }
  })

  return (
    <>
      <PageHead title={HEAD[head.verdict]} note={<>Проверки идут на GitHub после каждого коммита. Страница читает их оттуда и обновляется раз в {ci.hasToken ? 'минуту' : 'пять минут'}. Сейчас на main: <a href={head.url} target="_blank" rel="noreferrer" className="underline">{head.sha.slice(0, 7)}</a>, «{head.title}», {ago(head.at)}.</>} />

      {!ci.hasToken && <p className="max-w-[75ch] rounded-lg p-4 text-parchment" style={{ background: '#2e2414' }}>Ключа нет, поэтому подробно прочитаны только три последних коммита, а открытых PR не видно. Добавь в проект админки на Vercel переменную <code>CI_GITHUB_TOKEN</code> с ключом только на чтение.</p>}

      <Figures items={[
        { label: 'Проверок на коммите', value: fmt(head.checks.length), hint: head.detailed ? undefined : 'прочитан только общий итог' },
        { label: 'Красных', value: fmt(red) },
        { label: 'Ещё идут', value: fmt(going) },
        { label: 'Целиком зелёный коммит', value: greenBack < 0 ? 'нет' : greenBack === 0 ? 'этот' : `${fmt(greenBack)} назад`, hint: greenBack > 0 ? ci.commits[greenBack].sha.slice(0, 7) : greenBack < 0 ? `среди ${count(ci.commits.length, 'последнего', 'последних', 'последних')}` : undefined },
      ]} />

      <Block title="Сейчас на main">
        <ul className="grid grid-cols-[repeat(auto-fit,minmax(165px,1fr))] gap-3 md:grid-cols-[repeat(auto-fit,minmax(250px,1fr))] md:gap-3.5">
          {headChecks.map((c) => {
            const [word, color, bg] = TONE[c.verdict]
            const body = <><div className="text-parchment">{long(c.name)}</div><div className="hx-n text-2xl" style={{ color }}>{word}</div><div className="mt-1 text-sm text-parchment">{note(c, ci.commits)}</div></>
            return <li key={c.name} className="rounded-lg" style={{ background: bg }}>{c.url ? <a href={c.url} target="_blank" rel="noreferrer" className="block h-full rounded-lg p-4 hover:brightness-125">{body}</a> : <div className="p-4">{body}</div>}</li>
          })}
        </ul>
      </Block>

      {detailed.length > 1 && (
        <Block title="История по коммитам" note="Строка это коммит в main, новые сверху. Клетка ведёт на прогон. «–» значит, что проверка не успела отработать: это не поломка, но и не подтверждение.">
          <div className="hidden overflow-x-auto md:block">
            <table className="hx-table">
              <thead>
                <tr><th scope="col">Коммит</th>{names.map((n) => <th key={n} scope="col" title={long(n)}>{short(n)}</th>)}</tr>
              </thead>
              <tbody>
                {detailed.map((c) => (
                  <tr key={c.sha}>
                    <th scope="row" className="min-w-[220px] max-w-[340px]"><a href={c.url} target="_blank" rel="noreferrer" className="block truncate hover:underline">{c.title}</a><span className="text-sm font-normal text-muted-foreground">{c.sha.slice(0, 7)}, {ago(c.at)}</span></th>
                    {names.map((n) => {
                      const k = c.checks.find((x) => x.name === n)
                      return <td key={n}>{k ? <Mark verdict={k.verdict} label={long(n)} href={k.url} /> : null}</td>
                    })}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <ul className="md:hidden">
            {detailed.map((c) => {
              const off = names.flatMap((n) => c.checks.filter((k) => k.name === n && k.verdict !== 'pass'))
              return (
                <li key={c.sha} className="border-b border-border py-3 last:border-b-0">
                  <a href={c.url} target="_blank" rel="noreferrer" className="block truncate font-medium">{c.title}</a>
                  <div className="text-sm text-muted-foreground">{c.sha.slice(0, 7)}, {ago(c.at)}</div>
                  <div className="mt-2 flex flex-wrap gap-1">{names.map((n) => { const k = c.checks.find((x) => x.name === n); return k ? <Mark key={n} small verdict={k.verdict} label={long(n)} href={k.url} /> : null })}</div>
                  {off.length > 0 && <div className="mt-1.5 text-sm text-parchment">{off.map((k) => `${short(k.name)}: ${TONE[k.verdict][0].toLowerCase()}`).join(', ')}</div>}
                </li>
              )
            })}
          </ul>
        </Block>
      )}

      {detailed.length > 1 && (
        <Block title={`Надёжность за ${count(detailed.length, 'коммит', 'коммита', 'коммитов')}`} note="Отменённые прогоны в долю не входят: они ничего не проверили.">
          <div className="overflow-x-auto">
            <table className="hx-table">
              <thead><tr><th>Проверка</th><th>Прошла</th><th>Упала</th><th>Отменена</th><th>Обычно идёт</th></tr></thead>
              <tbody>
                {steady.map((s) => (
                  <tr key={s.name}>
                    <th scope="row"><span className="md:hidden">{short(s.name)}</span><span className="hidden md:inline">{long(s.name)}</span></th>
                    <td className="hx-n">{fmt(s.passed)}{s.passed + s.failed > 0 ? ` из ${fmt(s.passed + s.failed)}` : ''}</td>
                    <td className="hx-n" style={s.failed ? { color: TONE.fail[1] } : undefined}>{fmt(s.failed)}</td>
                    <td className="hx-n">{fmt(s.cancelled)}</td>
                    <td className="hx-n">{took(s.mean) || '–'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Block>
      )}

      {ci.pulls.length > 0 && (
        <Block title="Открытые PR" note="То, что ещё не влито. Красное здесь станет красным на main, если влить как есть.">
          <ul>
            {ci.pulls.map((p) => (
              <li key={p.number} className="grid grid-cols-[minmax(0,1fr)_auto] items-baseline gap-x-4 border-b border-border py-3 last:border-b-0">
                <a href={p.url} target="_blank" rel="noreferrer" className="truncate font-medium hover:underline">#{p.number} {p.title}</a>
                <span style={p.verdict ? { color: TONE[p.verdict][1] } : undefined}>{p.verdict ? TONE[p.verdict][0] : 'Прогона не было'}</span>
                <span className="col-span-2 truncate text-sm text-muted-foreground">{p.branch}{p.draft ? ', черновик' : ''}</span>
                {(p.failed.length > 0 || p.waiting > 0) && <span className="col-span-2 mt-1 text-sm text-parchment">{p.failed.length ? `Упали: ${p.failed.map(long).join('; ')}` : `Ещё идут: ${fmt(p.waiting)}`}</span>}
              </li>
            ))}
          </ul>
        </Block>
      )}

      {ci.others.length > 0 && (
        <Block title="Прочие прогоны" note="Это не тесты: картинки экранов для проверки глазами и отчёты. Показан последний прогон каждого.">
          <ul>
            {ci.others.map((o) => (
              <li key={o.workflow} className="grid grid-cols-[minmax(0,1fr)_auto] items-baseline gap-x-4 border-b border-border py-3 last:border-b-0">
                <a href={o.url} target="_blank" rel="noreferrer" className="truncate font-medium hover:underline">{o.workflow}</a>
                <span style={{ color: TONE[o.verdict][1] }}>{TONE[o.verdict][0]}</span>
                <span className="col-span-2 truncate text-sm text-muted-foreground">{o.branch}, {ago(o.at)}</span>
              </li>
            ))}
          </ul>
        </Block>
      )}
    </>
  )
}
