interface KillSwitch {
  key: string
  title: string
  /** A building, or an icon where no building fits. */
  building?: string
  icon?: string
  /** What happens to the players: the text of the closing dialog. */
  closes: string
  /** Under the title all the time: when to keep it open and when to close. */
  hint?: string
  whenOpen: string
  whenClosed: string
  closeButton: string
  /** Closed is an ordinary state here, not a breakdown: no red card and no line in the header. */
  quiet?: boolean
}

/**
 * The switches the game really obeys. The server checks `pvp_enabled` when a
 * fight starts and `iap_enabled` when a purchase is verified; the app hides the
 * same buttons. `iap_sandbox_enabled` decides on the server whether a purchase
 * made in Apple's sandbox is credited to everybody or to our own accounts only
 * (backend/src/lib/iap-sandbox.ts). No other flag is read as a switch, so none
 * is listed. Before adding one, wire it with isKillSwitchOn() in the backend.
 */
export const KILL_SWITCHES: readonly KillSwitch[] = [
  {
    key: 'pvp_enabled', title: 'Арена', building: 'arena',
    closes: 'Новые бои не начнутся. Кто уже дерётся, закончит бой.',
    whenOpen: 'Работает', whenClosed: 'Закрыто для всех', closeButton: 'Закрыть для всех',
  },
  {
    key: 'iap_enabled', title: 'Покупки за деньги', building: 'shop',
    closes: 'Кнопки оплаты спрячутся у всех. Уже купленное останется у игроков.',
    whenOpen: 'Работает', whenClosed: 'Закрыто для всех', closeButton: 'Закрыть для всех',
  },
  {
    key: 'iap_sandbox_enabled', title: 'Тестовые покупки', icon: 'reward-art-gems-few', quiet: true,
    hint: 'Бесплатные покупки проверяющих Apple и тестеров TestFlight. Перед отправкой на ревью открой, после выхода закрой.',
    closes: 'За тестовую покупку гемы получат только свои: команда и аккаунты, которые не считаются в статистике. Перед следующим ревью открой снова, иначе у проверяющего покупка не сработает и Apple вернёт сборку.',
    whenOpen: 'Гемы получают все', whenClosed: 'Гемы получают только свои', closeButton: 'Оставить только своим',
  },
]
