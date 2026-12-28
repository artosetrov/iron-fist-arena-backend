import Foundation

// MARK: - The words of the quest book
//
// Art approved the Russian pages in the prototype (2026-12-28). A fighter writes them himself,
// in the first person and with no word that would make him a man or a woman: one text fits
// every hero. The ids and their order are the server's (`backend/src/lib/game/story-quests.ts`).

struct QuestPage {
    struct Words {
        let en: String
        let ru: String
        init(_ en: String, _ ru: String) {
            self.en = en
            self.ru = ru
        }

        func callAsFunction(_ language: GameLanguage) -> String { language(en, ru) }
    }

    /// Where a seal of the page leads.
    struct Way: Identifiable {
        let place: LorePlace
        let name: Words
        var id: String { name.en }
    }

    let id: String
    let act: Int
    let title: Words
    let task: Words
    let story: Words
    /// Written under the page when it is done.
    let end: Words
    /// The picture on the page.
    let figure: String
    let ways: [Way]

    static func of(_ id: String) -> QuestPage? { all.first { $0.id == id } }

    /// Its number within its act, from 1.
    var number: Int { (Self.all.filter { $0.act == act }.firstIndex { $0.id == id } ?? 0) + 1 }

    private static let arena = Way(place: .building("arena"), name: Words("The Arena", "Арена"))
    static let tavern = Way(place: .building("tavern"), name: Words("The Tavern", "Таверна"))
    static let descent = Way(place: .building("dungeon"), name: Words("The Door", "Дверь"))
    private static let yard = Way(place: .dungeon("training_camp"), name: Words("The Arena Yard", "Двор арены"))
    /// The quickest way to a level the hero lacks.
    static let levels = arena

    private static func spot(_ name: String, _ en: String, _ ru: String) -> Way {
        Way(place: .spot(name), name: Words(en, ru))
    }

    static let all: [QuestPage] = [
        QuestPage(id: "first_blood", act: 0, title: Words("First Blood", "Первая кровь"),
                  task: Words("Win your first fight in the arena", "Выиграть первый бой на арене"),
                  story: Words("On the sand nobody asks what you are here for. They ask how many buckets there are in you. Somebody stands across from me with the same eyes.",
                               "На песке не спрашивают, за что ты здесь. Спрашивают, сколько в тебе вёдер. Напротив стоит кто-то с такими же глазами."),
                  end: Words("He is down. The man with the bucket got there before the healer. He did not write down the win. He wrote down how much came out.",
                             "Он лежит. Человек с ведром пришёл раньше лекаря. Победу не записал. Записал, сколько натекло."),
                  figure: "building-arena", ways: [arena]),
        QuestPage(id: "borrowed_iron", act: 0, title: Words("Another Man's Iron", "Чужое железо"),
                  task: Words("Buy armor from Snirk and put it on", "Купить и надеть броню у Снирка"),
                  story: Words("Snirk sells what was taken off the losers. The holes are still in it. He says it breathes better that way.",
                               "Снирк продаёт то, что сняли с проигравших. Дырки не заделаны. Он говорит, так дышится легче."),
                  end: Words("It fits. There is a name scratched inside, not mine. The last owner has no complaints.",
                             "Сидит плотно. Внутри нацарапано имя, не моё. Прежний хозяин не жалуется."),
                  figure: "npc-merchant", ways: [Way(place: .building("shop"), name: Words("Snirk's Shop", "Лавка Снирка"))]),
        QuestPage(id: "nobody_dies", act: 0, title: Words("Three Times and Nobody Dies", "Три раза подряд никто не умирает"),
                  task: Words("Win 3 fights", "Выиграть 3 боя"),
                  story: Words("Yesterday they opened my side to the rib. In the morning there was a pink line. Nobody to ask: it is the same with everyone.",
                               "Вчера мне вскрыли бок до ребра. Утром там розовая полоска. Спросить не у кого: у всех так."),
                  end: Words("Three fights, three dead men. By evening all three were swearing at the gate. People here have forgotten how to die properly.",
                             "Три боя, три покойника. К вечеру все трое ругались у ворот. Здесь разучились умирать как следует."),
                  figure: "npc-arena", ways: [arena]),
        QuestPage(id: "two_books", act: 0, title: Words("Two Books", "Две книги"),
                  task: Words("Take a reward from the chronicler and ask him about his books", "Забрать награду у летописца и расспросить его"),
                  story: Words("Velmor has two books. One he shows you himself. On the other he keeps his elbow.",
                               "У Вельмора две книги. Одну он показывает сам. На второй держит локоть."),
                  end: Words("In the first are my fights. In the second, buckets of blood, day by day. The second one the king reads.",
                             "В первой мои бои. Во второй вёдра крови, по дням. Вторую читает король."),
                  figure: "npc-chronicler", ways: [Way(place: .building("achievements"), name: Words("The Chronicler", "Зал летописца"))]),
        QuestPage(id: "the_pass", act: 0, title: Words("The Pass", "Пропуск"),
                  task: Words("Reach level 4 and speak to Gretta", "Дойти до уровня 4 и поговорить с Греттой"),
                  story: Words("Gretta sees people off beyond the wall. She sits in the tavern, drinks and counts those who left. Those who came back she does not count: no point in starting, she says.",
                               "За стену провожает Гретта. Сидит в таверне, пьёт, считает ушедших. Вернувшихся не считает: говорит, незачем начинать."),
                  end: Words("“You will get as far as they have heard of you. Past that you are just meat with a smell.”",
                             "«Докуда о тебе слышали, дотуда и дойдёшь. Дальше ты просто мясо с запахом»."),
                  figure: "npc-dungeon", ways: [tavern]),

        QuestPage(id: "five_backs", act: 1, title: Words("Five Backs", "Пять спин"),
                  task: Words("Win at the Standing Stones", "Пройти «Пятеро» у Стоячих камней"),
                  story: Words("The stones stand back to back, like fighters who have been surrounded. One has fallen. The rest pretend not to notice.",
                               "Камни стоят спина к спине, как бойцы, которых окружили. Один упал. Остальные делают вид, что не заметили."),
                  end: Words("For four hundred years they brought the best ones here. In the fallen stone there is a dent from a knee. Somebody begged here for a very long time.",
                             "Четыреста лет сюда водили лучших. На упавшем камне вмятина от колена. Кто-то здесь очень долго просил."),
                  figure: "spot-stones", ways: [spot("Standing Stones", "Standing Stones", "Стоячие камни")]),
        QuestPage(id: "nobodys_sword", act: 1, title: Words("Nobody's Sword", "Ничей меч"),
                  task: Words("Pull at the sword in the field", "Потянуть меч в поле"),
                  story: Words("The sword sticks out of the ground like a bone out of a wound. Two ravens sit on the guard. They are not waiting for the sword. They are waiting for whoever pulls.",
                               "Меч торчит из земли, как кость из раны. На гарде два ворона. Ждут не меч. Ждут того, кто потянет."),
                  end: Words("It gave a finger's width and stopped. The grip is twice as wide as my palm. Whoever dropped it was bigger than a man.",
                             "Поддался на палец и встал. Рукоять вдвое шире моей ладони. Его выронил кто-то больше человека."),
                  figure: "spot-sword", ways: [spot("The Giant's Sword", "The Giant's Sword", "Меч в поле")]),
        QuestPage(id: "the_yard", act: 1, title: Words("The Yard", "Двор"),
                  task: Words("Slay the first boss of the Training Camp", "Убить первого босса во Дворе арены"),
                  story: Words("They rake the sand from the arena in here, together with what has soaked into it. For years. At night it stirs.",
                               "Песок с арены сгребают сюда вместе с тем, что в него впиталось. Годами. Ночью он шевелится."),
                  end: Words("The sand had brought the thing to life. A torn corner of a page fell off it. The letters are old, the blood is fresh.",
                             "Тварь ожила от песка. С неё упал оторванный угол страницы. Буквы старые, кровь свежая."),
                  figure: "building-dungeon-training-camp", ways: [yard]),
        QuestPage(id: "bones_by_the_fire", act: 1, title: Words("Bones by the Fire", "Кости у костра"),
                  task: Words("Play the hunters at the Beast Bones", "Сыграть с охотниками в Рёбрах"),
                  story: Words("The hunters sit inside a beast of which only the ribs are left. This is their third night at the game. Nobody sleeps, and nobody says why.",
                               "Охотники сидят внутри зверя, от которого остались рёбра. Играют третью ночь. Никто не спит, и никто не говорит почему."),
                  end: Words("They are waiting for a thing with six fingers. They let me play so that somebody would sit with his back to the dark.",
                             "Они ждут шестипалую тварь. Меня взяли в игру, чтобы кто-то сидел спиной к темноте."),
                  figure: "spot-bones", ways: [spot("Beast Bones", "Beast Bones", "Рёбра")]),
        QuestPage(id: "who_went_before", act: 1, title: Words("The One Before You", "Тот, кто шёл до тебя"),
                  task: Words("Walk the Pine Trail and light the Hanged Lantern", "Пройти Сосновую тропу и зажечь Фонарь"),
                  story: Words("There are somebody's tracks on the trail. They lead to the dragon. None lead back.",
                               "На тропе чужие следы. Ведут к дракону. Обратных нет."),
                  end: Words("The lantern burns. Another fighter lit it before me. He did not come back to put it out.",
                             "Фонарь горит. До меня его зажигал другой боец. Погасить он не вернулся."),
                  figure: "spot-lantern", ways: [spot("Pine Trail", "Pine Trail", "Сосновая тропа"),
                                                 spot("The Hanged Lantern", "The Hanged Lantern", "Фонарь")]),
        QuestPage(id: "the_backed", act: 1, title: Words("The Table for the Backed", "Стол для тех, на кого ставят"),
                  task: Words("Hear Grotmund out", "Выслушать Гротмунда"),
                  story: Words("Grotmund wipes one and the same mug. He tells about that night only to those people bet on. Somebody has bet on me.",
                               "Гротмунд протирает одну и ту же кружку. Про ту ночь он рассказывает только тем, на кого ставят. На меня поставили."),
                  end: Words("He told how they tore the arm off the Remembering. At the end he added: “I got the wrong palm.” The mug is still dirty.",
                             "Рассказал, как Помнящему оторвали руку. Под конец добавил: «Я ошибся ладонью». Кружка всё ещё грязная."),
                  figure: "npc-tavern", ways: [tavern]),
        QuestPage(id: "night_shift", act: 1, title: Words("The Night Shift", "Ночная смена"),
                  task: Words("Send a cart down the mine, then unload the Lost Cart", "Спуститься в шахту и разобрать Потерянную вагонетку"),
                  story: Words("Thorgul pays for stone and does not ask what else got into the cart. Down there somebody keeps loading, though the shift ended long ago.",
                               "Торгул платит за камень и не спрашивает, что ещё попало в вагонетку. Внизу грузят, хотя смена давно кончилась."),
                  end: Words("The cart is unloaded. Among the bones there is something blue. Thorgul said not to lick it.",
                             "Вагонетка разобрана. Среди костей попадается синее. Торгул велел не лизать."),
                  figure: "spot-cart", ways: [Way(place: .building("gold-mine"), name: Words("The Mine", "Шахта")),
                                              spot("The Lost Cart", "The Lost Cart", "Потерянная вагонетка")]),
        QuestPage(id: "the_quota", act: 1, title: Words("The Quota", "Норма"),
                  task: Words("Hear the herald, look at the season and at the board of names", "Послушать глашатая, открыть сезон и доску имён"),
                  story: Words("The herald reads out the new quota of blood. The crowd claps. Clapping is part of the quota too.",
                               "Глашатай читает новую норму крови. Толпа хлопает. Хлопать тоже входит в норму."),
                  end: Words("They raise the quota when the dragon turns over. All this month he has not lain still.",
                             "Норму поднимают, когда дракон ворочается. Весь этот месяц он не лежит спокойно."),
                  figure: "npc-herald", ways: [Way(place: .building("battlepass"), name: Words("The Herald", "Глашатай")),
                                               Way(place: .building("ranks"), name: Words("The Board of Names", "Доска имён"))]),
        QuestPage(id: "ten_times", act: 1, title: Words("Ten Times on the Sand", "Десять раз на песок"),
                  task: Words("Win 10 fights in the arena", "Выиграть 10 боёв на арене"),
                  story: Words("Kazzar calls everyone “you”. A name has to be earned. The price is ten fights.",
                               "Каззар зовёт всех «ты». Имя у него надо заработать. Цена: десять боёв."),
                  end: Words("Ten. Kazzar called me by my name and spat. I think that was praise.",
                             "Десять. Каззар назвал меня по имени и сплюнул. Похоже, это похвала."),
                  figure: "npc-arena", ways: [arena]),
        QuestPage(id: "bonebreaker", act: 1, title: Words("Bonebreaker", "Костолом"),
                  task: Words("Slay Bragg in the Training Camp", "Убить Брагга во Дворе арены"),
                  story: Words("Bragg was third on the board of names. He went no further, though he could have. Now he stands last in the Yard, and the beasts walk around him.",
                               "Брагг был третьим на доске имён. Дальше не пошёл, хотя мог. Теперь стоит последним во Дворе, и твари его обходят."),
                  end: Words("I have the first page. Bragg got as far as the door, listened to who was breathing behind it, and went back to breaking other people's bones. His own, he says, are dearer.",
                             "Страница первая у меня. Брагг дошёл до двери, послушал, кто за ней дышит, и вернулся ломать чужие кости. Свои, говорит, дороже."),
                  figure: "boss-arena-warden-full", ways: [yard]),
    ]
}

// MARK: - The acts

/// A chapter of the story and its title card.
struct QuestAct {
    /// What drifts over the painting.
    enum Drift { case ember, blueEmber, ash, snow }

    let act: Int
    let number: QuestPage.Words
    let name: QuestPage.Words
    /// What the act asks; it is said on the card.
    let question: QuestPage.Words
    /// The part of the painting the card moves towards.
    let focus: (x: Double, y: Double)
    let drift: Drift

    var painting: String { "quest-act-\(act)" }

    static let all: [QuestAct] = [
        QuestAct(act: 0, number: .init("Prologue", "Пролог"), name: .init("Sand", "Песок"),
                 question: .init("How do you live through this?", "Как здесь выжить?"), focus: (0.5, 0.66), drift: .ember),
        QuestAct(act: 1, number: .init("Act I", "Акт I"), name: .init("Meat", "Мясо"),
                 question: .init("What are we all fighting for?", "За что мы все дерёмся?"), focus: (0.5, 0.66), drift: .ash),
        QuestAct(act: 2, number: .init("Act II", "Акт II"), name: .init("Thieves", "Воры"),
                 question: .init("Who stole the hand?", "Кто украл руку?"), focus: (0.5, 0.64), drift: .ash),
        QuestAct(act: 3, number: .init("Act III", "Акт III"), name: .init("The King's Larder", "Кладовая короля"),
                 question: .init("Who gains by it?", "Кому это выгодно?"), focus: (0.62, 0.7), drift: .snow),
        QuestAct(act: 4, number: .init("Act IV", "Акт IV"), name: .init("Witnesses", "Свидетели"),
                 question: .init("Who began that night?", "Кто начал ту ночь?"), focus: (0.5, 0.45), drift: .ash),
        QuestAct(act: 5, number: .init("Act V", "Акт V"), name: .init("The Door", "Дверь"),
                 question: .init("What if you get there?", "Что будет, если дойти?"), focus: (0.51, 0.6), drift: .blueEmber),
    ]

    static func of(_ act: Int) -> QuestAct { all[min(max(act, 0), all.count - 1)] }

    /// The end of act I, over the well.
    static let turn: [QuestPage.Words] = [
        .init("The page lay on the counter. Will the Remembering come back?", "Страница легла на стойку. Вернётся ли Помнящий?"),
        .init("“He never left. You drank him this morning.”", "«Он не уходил. Ты пил его сегодня утром»."),
    ]
}

// MARK: - The things on the table

/// What lies about the quest book. A touch says one line of the lore.
struct QuestThing: Identifiable {
    let id: String
    let name: QuestPage.Words
    let line: QuestPage.Words
    /// Its place in the painting of the room, 390 x 844.
    let frame: CGRect
    var lean: Double = 0
    /// The blood in it is his: it glows.
    var isAlive = false

    var asset: String { "quest-thing-" + id }
    var isGlass: Bool { ["blue", "jar", "red", "vials", "ink"].contains(id) }

    static let all: [QuestThing] = [
        QuestThing(id: "tally", name: .init("A bone with notches", "Кость с зарубками"),
                   line: .init("A notch for everyone he broke. The room ran out before the fighters did.", "Зарубка за каждого, кого он сломал. Место кончилось раньше, чем бойцы."),
                   frame: CGRect(x: 104, y: 606, width: 48, height: 47), lean: -14),
        QuestThing(id: "blue", name: .init("A blue flask", "Синяя склянка"),
                   line: .init("From the well. It has been left to settle for forty years. The blue has not settled.", "Из колодца. Отстаивается сорок лет. Синее не осело."),
                   frame: CGRect(x: 152, y: 559, width: 37, height: 89), isAlive: true),
        QuestThing(id: "jar", name: .init("A jar with a finger", "Банка с мизинцем"),
                   line: .init("A Cutter's little finger. They hand it in on the day they come of age. Nobody asks for it back.", "Мизинец Обрезчика. Сдают в день совершеннолетия. Обратно не просят."),
                   frame: CGRect(x: 193, y: 567, width: 44, height: 78)),
        QuestThing(id: "red", name: .init("Snirk's flask", "Склянка Снирка"),
                   line: .init("No more than two a day. The third comes out along with the first two.", "Больше двух в день нельзя. Третья выходит вместе с первыми двумя."),
                   frame: CGRect(x: 240, y: 579, width: 45, height: 69)),
        QuestThing(id: "vials", name: .init("Three vials", "Три склянки"),
                   line: .init("Water, blood and an empty one. Doctor Vran says the empty one is worth the most.", "Вода, кровь и пустая. Доктор Вран говорит, пустая самая ценная."),
                   frame: CGRect(x: 289, y: 585, width: 44, height: 67), lean: 3),
        QuestThing(id: "rat", name: .init("A rat's skull", "Крысиный череп"),
                   line: .init("From the forty-second well. The teeth went blue while it was alive.", "Из сорок второго колодца. Зубы посинели при жизни."),
                   frame: CGRect(x: 335, y: 604, width: 48, height: 45)),
        QuestThing(id: "teeth", name: .init("Teeth and coppers", "Зубы и медяки"),
                   line: .init("Somebody's stakes. He ran out of coins before he ran out of teeth.", "Чьи-то ставки. Монеты кончились раньше зубов."),
                   frame: CGRect(x: 148, y: 802, width: 38, height: 31)),
        QuestThing(id: "ink", name: .init("An inkpot", "Чернильница"),
                   line: .init("The ink is fresh. Do not ask out of whom.", "Чернила свежие. Не спрашивай, из кого."),
                   frame: CGRect(x: 328, y: 632, width: 44, height: 78)),
        QuestThing(id: "wax", name: .init("Wax and a seal", "Сургуч и печать"),
                   line: .init("While the wax is warm you can still change your mind. It has gone cold.", "Пока воск тёплый, дело можно переиграть. Он уже остыл."),
                   frame: CGRect(x: 330, y: 708, width: 44, height: 35)),
        QuestThing(id: "knife", name: .init("A knife", "Нож"),
                   line: .init("It cuts pages. It used to cut other things.", "Им режут страницы. Раньше резали не страницы."),
                   frame: CGRect(x: 328, y: 742, width: 42, height: 45), lean: 14),
        QuestThing(id: "rune-blue", name: .init("A rune", "Руна"),
                   line: .init("A blow of the Remembering. Drive it into a bone and your blood will learn it.", "Удар Помнящего. Вобьёшь в кость, и кровь его выучит."),
                   frame: CGRect(x: 8, y: 780, width: 44, height: 44), lean: -6, isAlive: true),
        QuestThing(id: "rune-broken", name: .init("A broken rune", "Сломанная руна"),
                   line: .init("A great one. The bone did not hold. Neither did the fighter.", "Великая. Кость не выдержала. Боец тоже."),
                   frame: CGRect(x: 56, y: 786, width: 42, height: 41), lean: 8),
        QuestThing(id: "rune-red", name: .init("A small rune", "Малая руна"),
                   line: .init("Picked up from an ordinary fighter. It hits worse, but it does not look at you.", "Подсмотрена у простого бойца. Бьёт хуже, зато не смотрит на тебя."),
                   frame: CGRect(x: 102, y: 782, width: 39, height: 40), lean: 12),
    ]

    /// Where the book itself lies.
    static let book = CGRect(x: 146, y: 640, width: 176, height: 160)
}
