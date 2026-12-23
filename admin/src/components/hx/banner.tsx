import { Sprite } from './sprite'

/** Section opener with a painted scene from the game on the right. */
export function Banner({ scene, title, note, children }: { scene: string; title: React.ReactNode; note?: React.ReactNode; children?: React.ReactNode }) {
  return (
    <div className="flex flex-col overflow-hidden rounded-[10px] border border-edge bg-card md:flex-row">
      <div className="flex flex-1 flex-col justify-center gap-2 px-5 py-5 md:px-6">
        <h1 className="text-[1.875rem] md:text-[2.125rem]">{title}</h1>
        {note && <p className="max-w-[60ch] text-parchment">{note}</p>}
        {children}
      </div>
      <Sprite sheet="scene" name={scene} className="order-first aspect-[8/3] w-full md:order-none md:w-[42%] md:max-w-[512px] md:self-stretch" />
    </div>
  )
}
