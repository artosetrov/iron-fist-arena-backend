import { cn } from '@/lib/utils'

export function PageHead({ title, note, children }: { title: React.ReactNode; note?: React.ReactNode; children?: React.ReactNode }) {
  return (
    <div className="flex flex-wrap items-end justify-between gap-x-6 gap-y-2">
      <div className="min-w-0">
        <h1 className="text-[2rem] md:text-[2.125rem]">{title}</h1>
        {note && <p className="mt-1 max-w-[75ch] text-muted-foreground">{note}</p>}
      </div>
      {children}
    </div>
  )
}

export function Block({ title, note, action, className, children }: { title: React.ReactNode; note?: React.ReactNode; action?: React.ReactNode; className?: string; children: React.ReactNode }) {
  return (
    <section className={cn('min-w-0', className)}>
      <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
        <h2 className="hx-h2">{title}</h2>
        {action}
      </div>
      {children}
      {note && <p className="mt-3 max-w-[75ch] text-sm text-muted-foreground">{note}</p>}
    </section>
  )
}

export function Figures({ items }: { items: { label: string; value: React.ReactNode; hint?: React.ReactNode }[] }) {
  return (
    <dl className="grid grid-cols-[repeat(auto-fit,minmax(150px,1fr))] border-y border-border">
      {items.map((i) => (
        <div key={i.label} className="py-3.5 pr-4">
          <dt className="text-sm text-muted-foreground">{i.label}</dt>
          <dd className="hx-n text-[2rem] font-medium leading-tight">{i.value}</dd>
          {i.hint && <dd className="text-sm text-muted-foreground">{i.hint}</dd>}
        </div>
      ))}
    </dl>
  )
}

/** Horizontal bars with the label on the left and the number on the right. */
export function Bars({ rows, labelWidth = '150px' }: { rows: { label: React.ReactNode; value: number; text: string; icon?: React.ReactNode }[]; labelWidth?: string }) {
  const max = Math.max(1, ...rows.map((r) => r.value))
  return (
    <div>
      {rows.map((r, i) => (
        <div key={i} className="grid min-h-9 items-center gap-2.5" style={{ gridTemplateColumns: `minmax(0, ${labelWidth}) 1fr auto` }}>
          <span className="flex min-w-0 items-center gap-2.5">{r.icon}<span className="min-w-0">{r.label}</span></span>
          <span className="h-3 rounded-xs bg-primary" style={{ width: `${Math.max(1, (r.value / max) * 100)}%` }} />
          <span className="hx-n text-right text-[1.0625rem]">{r.text}</span>
        </div>
      ))}
    </div>
  )
}
