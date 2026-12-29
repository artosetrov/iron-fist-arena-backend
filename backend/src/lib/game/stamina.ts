// =============================================================================
// stamina.ts — Stamina regeneration calculation
// =============================================================================

import { getStaminaConfig } from './live-config';

export interface StaminaResult {
  stamina: number;
  updated: boolean;
  /**
   * What `last_stamina_update` must say when this stamina, or what is left of it
   * after a price, is stored. Not "now": the minutes run since the last whole
   * point belong to the next one. Every fight used to store "now" and burn them,
   * the free ones included, so a hero with a fight every few minutes regenerated
   * nothing while he played (QA 2026-12-28).
   */
  since: Date;
}

/**
 * Calculate the current stamina based on time elapsed since last update.
 *
 * Regenerates REGEN_RATE point(s) per REGEN_INTERVAL_MINUTES.
 * Capped at maxStamina.
 *
 * @param currentStamina   The stored stamina value
 * @param maxStamina       The character's maximum stamina
 * @param lastUpdate       Timestamp of the last stamina update
 * @returns                The new stamina value, whether it changed, and the
 *                         moment to store with it (`since`)
 */
export async function calculateCurrentStamina(
  currentStamina: number,
  maxStamina: number,
  lastUpdate: Date,
): Promise<StaminaResult> {
  // A full bar has no clock running: the next point counts from when it is spent.
  if (currentStamina >= maxStamina) {
    return { stamina: maxStamina, updated: false, since: new Date() };
  }

  const staminaConfig = await getStaminaConfig();

  const now = Date.now();
  const elapsed = now - lastUpdate.getTime();
  const minutesElapsed = elapsed / (1000 * 60);

  const intervals = Math.floor(minutesElapsed / staminaConfig.REGEN_INTERVAL_MINUTES);
  const pointsToRegen = intervals * staminaConfig.REGEN_RATE;

  if (pointsToRegen <= 0) {
    return { stamina: currentStamina, updated: false, since: lastUpdate };
  }

  const newStamina = Math.min(currentStamina + pointsToRegen, maxStamina);
  return {
    stamina: newStamina,
    updated: newStamina !== currentStamina,
    since: newStamina >= maxStamina
      ? new Date(now)
      : new Date(lastUpdate.getTime() + intervals * staminaConfig.REGEN_INTERVAL_MINUTES * 60_000),
  };
}
