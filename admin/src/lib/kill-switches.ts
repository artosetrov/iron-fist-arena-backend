/**
 * The switches the game really obeys. The server checks `pvp_enabled` when a
 * fight starts and `iap_enabled` when a purchase is verified; the app hides the
 * same buttons. No other flag is read anywhere, so none is listed. Before adding
 * one, wire it with isKillSwitchOn() in the backend.
 */
export const KILL_SWITCHES = [
  { key: 'pvp_enabled', title: 'Арена', building: 'arena', closes: 'Новые бои не начнутся. Кто уже дерётся, закончит бой.' },
  { key: 'iap_enabled', title: 'Покупки за деньги', building: 'shop', closes: 'Кнопки оплаты спрячутся у всех. Уже купленное останется у игроков.' },
] as const
