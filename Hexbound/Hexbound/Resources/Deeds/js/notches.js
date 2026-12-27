// Ten notches of difficulty at a place (Art, 2026-12-27: "the mini-games must get harder, say ten levels").
// The server keeps which are open and what each pays (world-deeds.ts); here is what a notch changes in its game.
// `base` is the game as it was before there were notches: it is played when nobody named one, and in the shown round
// (js/demo.js). at[n - 1] is laid over it. `say` is the notch's own brief: what is wanted, in its own numbers.
// Something new enters a game on the tenth notch, in most of them on the fifth too. The odds were played through by a bot.
(function () {
  const HX = window.HX;
  const HALF = ' Для новой зарубки унеси хотя бы половину.';
  HX.NOTCH = {
    // The puzzles whose boards are made ahead (scripts/deeds_levels.py): the notch picks the deck, the board says the rest.
    queens: { say: (p, b) => 'Расставь ' + (b.n === 5 ? 'пятерых' : b.n === 6 ? 'шестерых' : 'семерых') + ': по одному в ряд, в столбец и на землю, не вплотную.' + (b.given != null ? ' Один уже стоит.' : '') + (b.void ? ' В яму ставить нельзя.' : '') },
    zip: { say: (p, b) => 'От первого фонаря к последнему, по порядку и через каждую поляну. Фонарей: ' + b.marks.length + '.' + (b.logs ? ' Поваленные стволы обходи.' : '') },
    arrows: { say: (p, b) => 'Тяни корни, перед которыми свободно. ' + (b.lives === 1 ? 'Первый же шум будит лес.' : 'Лес проснётся на шуме №' + (b.lives || 3) + '.') },
    sort: { say: (p, b) => 'Собери в каждой вагонетке что-то одно. Видов груза: ' + (new Set(b.carts.flat())).size + '.' + (b.dark ? ' Часть груза в ящиках: что там, видно, когда ящик сверху.' : '') },
    rivets: { say: (p, b) => 'Собирай по три одного мастера. Мастеров: ' + (new Set(b.rivets.map((r) => r.c))).size + ', мест в лотке: ' + b.tray + '.' + (b.rivets.some((r) => r.rust) ? ' Ржавую сначала поскреби: чья она, не видно.' : '') },

    // extra: slabs that lie about the yard besides the half-paved rows. small: no big slabs in the tray.
    blocks: { base: { goal: 5, extra: 0 }, at: [{ goal: 3, small: true }, { goal: 4, small: true }, {}, { extra: 3 }, { goal: 6, extra: 4 }, { goal: 7, extra: 5 }, { goal: 8, extra: 6 }, { goal: 8, extra: 8 }, { goal: 9, extra: 10 }, { goal: 10, extra: 12 }],
      say: (p) => 'Заполняй ряды и столбцы, полный тонет. Утопить надо: ' + p.goal + '.' + (p.extra ? ' На погосте уже лежат лишние плиты.' : '') },
    merge: { base: { goal: 6, moves: 42, stone: [4, 3, 2, 2, 1, 1] }, at: [{ goal: 5, moves: 30, stone: [3, 2, 2, 1, 1] }, { moves: 50 }, {}, { moves: 34 },
      { goal: 7, moves: 56, stone: [5, 4, 4, 3, 2, 2] }, { goal: 7, moves: 50, stone: [5, 4, 4, 3, 2, 2] }, { goal: 7, moves: 36, stone: [6, 4, 4, 3, 2, 1] },
      { goal: 8, moves: 64, stone: [7, 5, 4, 4, 3, 2] }, { goal: 8, moves: 56, stone: [7, 5, 4, 4, 3, 2] }, { goal: 8, moves: 70, stone: [7, 5, 4, 4, 3, 2], jam: true }],
      say: (p) => 'Сдвигай, одинаковое слипается. Собери последнюю кость лестницы. Оборотов: ' + p.moves + '.' + (p.jam ? ' Одну ячейку заклинило.' : '') },
    // bones: how many cells each piece takes. lie: one number in the ground is a step too big.
    dig: { base: { strikes: 16, bones: [3, 2, 1] }, at: [{ bones: [3, 2] }, { bones: [3, 2], strikes: 14 }, {}, { strikes: 14 }, { strikes: 13 }, { bones: [3, 2, 2, 1], strikes: 20 }, { bones: [3, 2, 2, 1], strikes: 18 }, { bones: [3, 2, 2, 1], strikes: 17 }, { bones: [3, 2, 2, 1], strikes: 16 }, { bones: [3, 2, 2, 1], strikes: 18, lie: true }],
      say: (p) => 'Цифра в яме: сколько шагов до ближайшей кости. Обломков: ' + p.bones.length + ', ударов: ' + p.strikes + '.' + (p.lie ? ' Одна цифра врёт: она на шаг больше.' : '') },

    // links[i]: what the ring i takes with it, and which way.
    rings: { base: { spare: 8, links: [[[1, 1]], [[2, -1]], []] }, at: [{ spare: 10, links: [[[1, 1]], [], []] }, { spare: 12 }, {}, { spare: 4 },
      { links: [[[1, 1]], [[2, -1]], [[3, 1]], []] }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], []], spare: 5 }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], []], spare: 2 },
      { links: [[[1, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []] }, { links: [[[1, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []], spare: 4 }, { links: [[[1, 1], [3, 1]], [[2, -1]], [[3, 1]], [[4, -1]], []], spare: 5 }],
      say: (p) => 'Своди все метки под стрелку, начни с внешнего кольца. Колец: ' + p.links.length + '.' + (p.links[0].length > 1 ? ' Внешнее тащит сразу два.' : '') },
    // pile: whose riddles. lies: how many lie in each.
    liar: { base: { pile: 'LIAR', rounds: 3, miss: 1, lies: 1 }, at: [{ rounds: 2 }, { miss: 2 }, {}, { miss: 0 }, { pile: 'LIAR4', miss: 2 }, { pile: 'LIAR4' }, { pile: 'LIAR4', miss: 0 }, { pile: 'LIAR5' }, { pile: 'LIAR5', miss: 0 }, { pile: 'LIAR52', lies: 2 }],
      say: (p) => ({ LIAR: 'Говорят трое, врёт один.', LIAR4: 'Говорят четверо, врёт один.', LIAR5: 'Говорят пятеро, врёт один.', LIAR52: 'Говорят пятеро, врут двое. Назови обоих.' })[p.pile] + (p.miss ? ' Ошибок можно: ' + p.miss + '.' : ' Ошибаться нельзя.') },
    faces: { base: { want: 3, time: 34 }, at: [{ want: 2 }, { want: 2, time: 26 }, {}, { time: 28 }, { want: 4, time: 40 }, { want: 4, time: 34 }, { want: 5, time: 42 }, { want: 5, time: 36 }, { want: 6, time: 42 }, { want: 6, time: 46, dim: true }],
      say: (p) => 'Найди во льду тех, кого ищут: ' + p.want + '. Секунд: ' + p.time + ', ошибка съедает четыре.' + (p.dim ? ' Приметы скупые: сравнивай лица.' : '') },
    // wide, true: how far off a pull may be to count, and to count as a clean one. beat: the ring's round, ms. drift: the mark moves.
    sword: { base: { wide: 28, clean: 12, beat: 1300 }, at: [{ wide: 40, clean: 16, beat: 1500 }, { wide: 34, clean: 14, beat: 1400 }, {}, { wide: 25, beat: 1200 }, { wide: 23, clean: 11, beat: 1100 }, { wide: 21, clean: 10, beat: 1050 }, { wide: 19, clean: 10, beat: 1000 }, { wide: 18, clean: 9, beat: 950 }, { wide: 17, clean: 9, beat: 900 }, { wide: 19, clean: 9, beat: 1100, drift: true }],
      say: (p) => 'Три рывка. Жми, когда кольцо ляжет на пунктир.' + (p.drift ? ' Пунктир не стоит на месте.' : '') + HALF },
    // open: how long the eyes are open, ms. noise: crows and flashes. fake: somebody else's eyes, not to ring at.
    watch: { base: { open: 950, noise: 5, need: 4, fake: 0 }, at: [{ open: 1500, noise: 2 }, { open: 1200, noise: 3 }, {}, { open: 900, noise: 6 }, { open: 850, noise: 8 }, { open: 850, noise: 8, need: 5 }, { open: 780, noise: 9, need: 5 }, { open: 720, noise: 9, need: 5 }, { open: 660, noise: 10, need: 5 }, { open: 720, noise: 7, need: 5, fake: 4 }],
      say: (p) => 'Открылись глаза: бей в колокол. Вороны и зарницы не в счёт. Нужно очков: ' + p.need + '.' + (p.fake ? ' Зелёные глаза чужие, на них не звони.' : '') },
    // fall: the ground goes at the soonest, and how much later at the latest. warn: how long before that the cracks show, ms. fake: cracks that lie.
    hold: { base: { fall: 5200, more: 5600, warn: 900, fake: 0 }, at: [{ fall: 7600, more: 4000, warn: 1500 }, { fall: 6400, more: 5000, warn: 1200 }, {}, { warn: 800 }, { warn: 720 }, { warn: 660 }, { warn: 610 }, { warn: 560 }, { warn: 520 }, { fall: 6000, more: 5000, warn: 640, fake: 2 }],
      say: (p) => 'Держи, сколько выдержишь. Пошли трещины: отпускай сразу.' + (p.fake ? ' Тонкая трещина врёт: стой дальше.' : '') + HALF },
    // crab: how many of a hundred are crabs. stay: how long a find lies, ms.
    tide: { base: { time: 16, need: 6, full: 10, crab: 22, stay: 1250 }, at: [{ need: 5, full: 8, crab: 8, stay: 1500 }, { need: 5, full: 9, crab: 15, stay: 1400 }, {}, { need: 7, full: 11, crab: 24, stay: 1150 }, { need: 8, full: 12, crab: 28, stay: 1100 }, { need: 9, full: 13, crab: 30, stay: 1050 }, { need: 9, full: 13, crab: 33, stay: 950 }, { need: 10, full: 14, crab: 34, stay: 900 }, { need: 11, full: 15, crab: 36, stay: 850 }, { time: 14, need: 10, full: 14, crab: 40, stay: 850 }],
      say: (p) => 'Хватай, что блестит. Нужно находок: ' + p.need + '. Крабов не трогай.' + (p.time < 16 ? ' Вода вернётся раньше.' : '') },
    // step: from one blow to the next, ms.
    vision: { base: { blows: 4, step: 1000 }, at: [{ blows: 3, step: 1100 }, { step: 1100 }, {}, { blows: 5 }, { blows: 6 }, { blows: 6, step: 850 }, { blows: 7, step: 850 }, { blows: 8, step: 800 }, { blows: 8, step: 650 }, { blows: 9, step: 500 }],
      say: (p) => 'Запомни удары и повтори по порядку. Ударов: ' + p.blows + '.' + (p.step < 700 ? ' Омут торопится.' : ' Омут покажет один раз.') },

    // dice: how many the lock has. clue: Edric says how many times he struck the head.
    lock: { base: { dice: 4, tries: 5, clue: true }, at: [{ tries: 7 }, { tries: 6 }, {}, { tries: 4 }, { tries: 4, clue: false }, { dice: 5 }, { dice: 5, clue: false }, { dice: 5, tries: 4 }, { dice: 5, tries: 4, clue: false }, { dice: 5, tries: 3, clue: false }],
      say: (p) => 'Подбери удары, которыми заперт сундук. Костей: ' + p.dice + ', попыток: ' + p.tries + '.' + (p.clue ? '' : ' Эдрик сегодня не в духе и не подскажет.') },
    // note: the paper under the door says where the Hand stands.
    lock2: { base: { dice: 5, tries: 6, note: true }, at: [{ dice: 4 }, { dice: 4, tries: 5 }, {}, { tries: 5 }, { tries: 4 }, { tries: 4, note: false }, { dice: 6, tries: 5 }, { dice: 6, tries: 4 }, { dice: 6, tries: 4, note: false }, { dice: 6, tries: 3, note: false }],
      say: (p) => 'Подбери грани замка. Рука в нём одна. Костей: ' + p.dice + ', попыток: ' + p.tries + '.' + (p.note ? ' Прочти записку.' : ' Записки сегодня нет.') },
    // guards: the shield dice of each (H, C, L by face); pots: what is in the pot behind him. hide: how many of the last one's faces are covered.
    bridge: { base: { guards: [['HHHCCL'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.25, 0.56, 1] }, at: [{ guards: [['HHHCCC'], ['HHHCCL']], pots: [0.4, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL']], pots: [0.2, 0.5, 1] }, {},
      { guards: [['HHHCCL'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.15, 0.35, 0.6, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']], pots: [0.15, 0.35, 0.6, 1] },
      { guards: [['HHHCCL'], ['HHCCLL'], ['CCCHHL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.3, 0.55, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.2, 0.35, 0.6, 1] }, { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HHCCLL']], pots: [0.1, 0.2, 0.35, 0.6, 1] },
      { guards: [['HHHCCL'], ['CCCHHL'], ['LLLCCH'], ['HHCCLL'], ['HHCCLL', 'HCCLLL']], pots: [0.1, 0.2, 0.35, 0.6, 1], hide: 3 }],
      say: (p) => 'Бей туда, чего на щите меньше. Стражников: ' + p.guards.length + '. После каждого можно забрать своё.' + (p.hide ? ' Последний прикрыл половину граней.' : '') + HALF },
    // throws: yours in all. again: how often a hunter rerolls. hunters: how many sit there.
    poker: { base: { throws: 3, again: 1, hunters: 1 }, at: [{ throws: 4, again: 0 }, { again: 0 }, {}, { throws: 4, again: 2 }, { throws: 4, hunters: 2 }, { again: 2 }, { throws: 2 }, { hunters: 2 }, { throws: 4, again: 2, hunters: 2 }, { again: 2, hunters: 2 }],
      say: (p) => (p.hunters > 1 ? 'Охотников двое, побей обоих.' : 'Собери руку старше, чем у охотника.') + ' Бросков у тебя: ' + p.throws + '.' },
  };
  HX.TOP = 10;
  // What this go is played with.
  HX.tune = (ctx, id) => { const N = HX.NOTCH[id] || {}, n = ctx.demo ? 0 : ctx.notch; return Object.assign({}, N.base, n && N.at ? N.at[n - 1] : null); };
  // The deck of a notch; null where the go has none, or its board is not made ahead.
  HX.notchDeck = (id, n) => (n && window.HX_NOTCH_LEVELS && window.HX_NOTCH_LEVELS[id] && window.HX_NOTCH_LEVELS[id][n]) || null;
  HX.notchBrief = (ctx, id) => { const N = HX.NOTCH[id]; return ctx.notch && N ? N.say(HX.tune(ctx, id), HX.L[id]) : null; };
})();
