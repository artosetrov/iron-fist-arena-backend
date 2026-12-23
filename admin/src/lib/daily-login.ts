/** Same shape as DailyLoginRewardDef in backend balance.ts. The app draws displayName and displayIcon as they come. */
export interface DailyReward { type: 'gold' | 'gems' | 'consumable'; amount: number; itemId?: string; displayName: string; displayIcon: string }

export const DAILY_POTIONS: Record<string, { ru: string; en: string; icon: string; art: string }> = {
  stamina_potion_small: { ru: 'Малое зелье стамины', en: 'Stamina Potion', icon: 'icon-stamina-small', art: 'icon-stamina' },
  stamina_potion_medium: { ru: 'Среднее зелье стамины', en: 'Medium Stamina Potion', icon: 'icon-stamina-small', art: 'icon-stamina' },
  stamina_potion_large: { ru: 'Большое зелье стамины', en: 'Large Stamina Potion', icon: 'icon-stamina-large', art: 'icon-stamina' },
  health_potion_small: { ru: 'Малое зелье здоровья', en: 'Health Potion', icon: 'icon-hp-potion-small', art: 'icon-potion' },
  health_potion_medium: { ru: 'Среднее зелье здоровья', en: 'Medium Health Potion', icon: 'icon-hp-potion-small', art: 'icon-potion' },
  health_potion_large: { ru: 'Большое зелье здоровья', en: 'Large Health Potion', icon: 'icon-hp-potion-large', art: 'icon-potion' },
}

/** Fills in the label and the icon. A reward saved without them shows up blank in the game. */
export function dailyReward(type: DailyReward['type'], amount: number, itemId?: string): DailyReward {
  if (type === 'gold') return { type, amount, displayName: `${amount} Gold`, displayIcon: 'icon-gold' }
  if (type === 'gems') return { type, amount, displayName: `${amount} ${amount === 1 ? 'Gem' : 'Gems'}`, displayIcon: 'icon-gems' }
  const id = itemId && DAILY_POTIONS[itemId] ? itemId : 'stamina_potion_small'
  return { type, amount, itemId: id, displayName: `${amount} ${DAILY_POTIONS[id].en}${amount === 1 ? '' : 's'}`, displayIcon: DAILY_POTIONS[id].icon }
}

export function dailyRewardRu(r: Pick<DailyReward, 'type' | 'amount' | 'itemId'>): { text: string; art: string } {
  if (r.type === 'gold') return { text: `${r.amount.toLocaleString('ru-RU')} золота`, art: 'icon-gold' }
  if (r.type === 'gems') return { text: `${r.amount.toLocaleString('ru-RU')} гемов`, art: 'icon-gems' }
  const p = DAILY_POTIONS[r.itemId ?? '']
  return { text: `${p?.ru ?? r.itemId}${r.amount > 1 ? ` ×${r.amount}` : ''}`, art: p?.art ?? 'icon-potion' }
}
