import { cn } from '@/lib/utils'

/**
 * Game art, packed into a few sheets under public/art. Each list is the reading
 * order of its sheet: adding a sprite means re-packing the sheet, not only this list.
 */
const ICONS = [
  'acc_aegis_of_dawn', 'acc_iron_shield', 'amu_eye_of_the_ascendant', 'arena-crest-bronze', 'arena-crest-diamond',
  'arena-crest-gold', 'arena-crest-grandmaster', 'arena-crest-master', 'arena-crest-platinum', 'arena-crest-silver',
  'belt_rope', 'building-achievements', 'building-arena', 'building-battlepass', 'building-black-market',
  'building-dungeon', 'building-gold-mine', 'building-guild-hall', 'building-ranks', 'building-shop',
  'building-tavern', 'chest_cloth_robe', 'chest_spiritweave', 'crest-gem', 'dice-emblem-warrior-chest',
  'dice-emblem-warrior-head', 'dice-emblem-warrior-legs', 'focus-crystal', 'glove_cloth_wraps', 'icon-backpack',
  'icon-balance', 'icon-bolt', 'icon-chest', 'icon-dungeon-rush', 'icon-fights',
  'icon-flame', 'icon-gems', 'icon-gold', 'icon-guild', 'icon-legendary-shard',
  'icon-lobby', 'class-arms-mage', 'icon-map', 'icon-medal', 'icon-potion',
  'icon-protection-scroll', 'icon-pvp-rating', 'class-arms-rogue', 'icon-settings', 'icon-shield',
  'icon-stamina', 'icon-strength', 'icon-sword', 'class-arms-tank', 'icon-training',
  'icon-weapon-offhand', 'icon-wins', 'icon-xp', 'legs_chain_leggings', 'legs_cloth_pants',
  'neck_bone_charm', 'npc-herald-face', 'npc-merchant-face', 'npc-sage-face', 'npc-smith-face',
  'portrait-frame-arena-diamond', 'portrait-frame-arena-gold', 'portrait-frame-arena-grandmaster', 'portrait-frame-bone-carver', 'portrait-frame-dragon-hoard',
  'portrait-frame-frozen-abyss', 'portrait-frame-fungal-grotto', 'portrait-frame-infernal-throne', 'portrait-frame-iron-warden', 'relic_heart_of_the_void',
  'reward-art-gems-few', 'reward-art-gems-heap', 'reward-art-gold-heap', 'reward-art-gold-purse', 'ring_copper',
  'ring_singularity', 'rune-mage-barrier', 'rune-mage-flame', 'rune-mage-flow', 'rune-mage-frost',
  'rune-mage-mana', 'rune-mage-meteor', 'rune-mage-mirror', 'rune-mage-spark', 'rune-mage-time',
  'rune-rogue-bloodletting', 'rune-rogue-dagger', 'rune-rogue-evasion', 'rune-rogue-reaper', 'rune-rogue-riposte',
  'rune-rogue-shadowstrike', 'rune-rogue-smoke', 'rune-rogue-vanish', 'rune-rogue-venom', 'rune-socket-empty',
  'rune-socket-locked', 'rune-tank-bastion', 'rune-tank-challenge', 'rune-tank-earthshatter', 'rune-tank-fortify',
  'rune-tank-ram', 'rune-tank-stone', 'rune-tank-thorns', 'rune-tank-unbreakable', 'rune-tank-wall',
  'rune-warrior-beast', 'rune-warrior-blade', 'rune-warrior-bulwark', 'rune-warrior-endurance', 'rune-warrior-frenzy',
  'rune-warrior-headsman', 'rune-warrior-mail', 'rune-warrior-oath', 'rune-warrior-wrath', 'ui-dice',
  'wpn_ascendant_blade', 'wpn_crystalcore_staff', 'wpn_rusty_sword', 'class-arms-warrior',
] as const
const SCENES = [
  'bg-arena', 'bg-gold-mine', 'bg-pit-abyssal-depths', 'bg-pit-clockwork-citadel', 'bg-pit-desecrated-catacombs',
  'bg-pit-frozen-abyss', 'bg-pit-fungal-grotto', 'bg-pit-infernal-throne', 'bg-pit-realm-of-light', 'bg-pit-scorched-mines',
  'bg-pit-shadow-realm', 'bg-pit-training-camp', 'bg-pit-volcanic-forge', 'bg-shop', 'rush2-bg-entrance',
] as const
const HALLS = [
  'barracks', 'cell', 'chapel', 'crypt', 'hoard',
  'inferno', 'sanctum', 'throne', 'war-chamber', 'warcamp',
] as const
const BUILDINGS = [
  'arena', 'shop', 'ranks', 'tavern', 'dungeon',
  'gold-mine', 'battlepass', 'guild-hall', 'achievements', 'black-market',
] as const
const ACHIEVEMENTS = [
  'first-prestige', 'prestige-3', 'pvp-first-blood', 'pvp-streak-10', 'pvp-streak-5',
  'pvp-wins-10', 'pvp-wins-100', 'pvp-wins-50', 'pvp-wins-500', 'rank-diamond',
  'rank-gold', 'rank-grandmaster', 'rank-silver', 'reach-level-10', 'reach-level-25',
  'reach-level-50', 'revenge-first', 'revenge-wins-10',
] as const

export type IconName = (typeof ICONS)[number]

const SHEETS = {
  icon: { list: ICONS as readonly string[], cols: 12, rows: 11, src: '/art/icons.webp' },
  scene: { list: SCENES as readonly string[], cols: 4, rows: 4, src: '/art/scenes.webp' },
  hall: { list: HALLS as readonly string[], cols: 10, rows: 1, src: '/art/halls.webp' },
  building: { list: BUILDINGS as readonly string[], cols: 5, rows: 2, src: '/art/buildings.webp' },
  achievement: { list: ACHIEVEMENTS as readonly string[], cols: 9, rows: 2, src: '/art/ach.webp' },
}
type Sheet = keyof typeof SHEETS

export function hasSprite(sheet: Sheet, name: string) {
  return SHEETS[sheet].list.includes(name)
}

export function Sprite({
  name,
  sheet = 'icon',
  size,
  className,
  style,
}: {
  name: string
  sheet?: Sheet
  /** Square size in px. Leave out when the box is sized by className. */
  size?: number
  className?: string
  style?: React.CSSProperties
}) {
  const s = SHEETS[sheet]
  const index = s.list.indexOf(name)
  if (index < 0) return <span aria-hidden className={cn('block shrink-0', className)} style={{ width: size, height: size, ...style }} />
  const x = ((index % s.cols) / (s.cols - 1)) * 100
  const y = s.rows > 1 ? (Math.floor(index / s.cols) / (s.rows - 1)) * 100 : 0
  return (
    <span
      aria-hidden
      className={cn('block shrink-0 bg-no-repeat', className)}
      style={{
        width: size,
        height: size,
        backgroundImage: `url(${s.src})`,
        backgroundSize: `${s.cols * 100}% ${s.rows * 100}%`,
        backgroundPosition: `${x}% ${y}%`,
        ...style,
      }}
    />
  )
}
