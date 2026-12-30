//
//  HeroShouts.swift
//  Hexbound
//
//  What heroes shout in a duel (Art, 2026-12-30: "so that the heroes also shout all sorts of
//  foul lines, with black humour, depending on who strikes and who is winning").
//  When they shout and who: `HeroShouter`.
//
//  Each race has its own mouth, and its joke stands on what it lost to the Remembering:
//    human     his name: a number on a stone, boots on credit, a mother who bets
//    orc       his rest: everything is a shift, a quota, a cart; being knocked out is a nap
//    skeleton  his death: envies everybody who still has one, finds flesh disgusting
//    demon     his sky: a priest fallen lower than all, polite while he skins you
//    beastfolk his forest: hungry, happy, full of fleas
//
//  Rules for a new line: 40 letters at most (it has to be read in the middle of a blow), the
//  last words are the funny ones, no church, no words of our own time. In Russian neither the
//  one who shouts nor the one shouted at may show a sex: no «я забыл», no «ты пришёл».
//  A new or changed line is silent until it is recorded: `scripts/npc_voice/hero_shouts.py`.
//

import Foundation

/// What has just happened to the one who shouts.
enum ShoutMoment: String, CaseIterable {
    /// His blow went through; it was a crit.
    case strike, crit
    /// A blow went through him; his guard took it, or it flew past.
    case hurt, guarded
    /// He is far ahead; there is little left of him.
    case ahead, behind
    /// The last blow was his; it was the end of him.
    case won, fallen
}

/// One line in both languages.
struct HeroShout: Equatable {
    let english: String
    let russian: String

    init(_ english: String, _ russian: String) {
        self.english = english
        self.russian = russian
    }

    func words(in language: GameLanguage) -> String { language(english, russian) }
}

enum HeroShouts {
    typealias Book = [ShoutMoment: [HeroShout]]

    static func book(of race: CharacterOrigin) -> Book {
        switch race {
        case .human: human
        case .orc: orc
        case .skeleton: skeleton
        case .demon: demon
        case .dogfolk: beastfolk
        }
    }

    // MARK: Human

    private static let human: Book = [
        .strike: [
            HeroShout("That was your good kidney!", "Это была твоя хорошая почка!"),
            HeroShout("Tuck your guts in, people are watching!", "Кишки заправь, люди смотрят!"),
            HeroShout("Pick up your teeth! Only yours!", "Подбери зубы! Только свои!"),
            HeroShout("Not much of a face! Let me fix it!", "Лицо так себе! Сейчас поправлю!"),
            HeroShout("They'll carve a zero on your stone!", "На плите тебе выбьют ноль!"),
        ],
        .crit: [
            HeroShout("Bring a bucket! No, two!", "Ведро сюда! Нет, два!"),
            HeroShout("And here was your liver!", "А вот тут была печень!"),
            HeroShout("Forget the healer! Get Mort!", "Лекаря не надо! Зовите Морта!"),
        ],
        .hurt: [
            HeroShout("My granny hits harder! And she's dead!", "Моя бабка бьёт больнее! А она мёртвая!"),
            HeroShout("Not there! There's a hole there already!", "Не туда! Там уже есть дырка!"),
            HeroShout("This shirt was clean! Since autumn!", "Рубаха была чистая! С осени!"),
            HeroShout("Careful! That eye is on loan!", "Аккуратнее! Глаз казённый!"),
        ],
        .guarded: [
            HeroShout("The clerk hits harder! With a quill!", "Писарь бьёт больнее! Пером!"),
            HeroShout("And they pay you for this?", "И за это тебе платят?"),
            HeroShout("Try again! I'll look away!", "Давай ещё раз! Я отвернусь!"),
            HeroShout("Was that a caress? Hands off!", "Это что, ласка? Убери руки!"),
        ],
        .ahead: [
            HeroShout("Got a will? Write me in!", "Завещание есть? Впиши меня!"),
            HeroShout("Mind the boots! They're mine next!", "Сапоги не пачкай! Мне в них ходить!"),
            HeroShout("Mort measured you this morning!", "Морт ещё утром снял с тебя мерку!"),
        ],
        .behind: [
            HeroShout("Still standing! Mostly!", "Я ещё стою! В основном!"),
            HeroShout("That's not all my blood! There's more!", "Это не вся кровь! Там ещё есть!"),
            HeroShout("I'll die out of spite! After you!", "Сдохну назло! Но после тебя!"),
        ],
        .won: [
            HeroShout("Bring a new one! This one broke!", "Несите нового! Это сломалось!"),
            HeroShout("What was your name? It's gone already!", "Как тебя звали? Уже не помню!"),
            HeroShout("I'll take the boots while they're warm!", "Сапоги снимаю, пока тёплые!"),
        ],
        .fallen: [
            HeroShout("Don't tell mother! She bet against me!", "Маме не говорите! Она ставила против!"),
            HeroShout("The boots were on credit! You pay now!", "Сапоги были в долг! Теперь плати ты!"),
            HeroShout("Fine! Same time tomorrow?", "Ладно! Завтра в это же время?"),
        ],
    ]

    // MARK: Orc

    private static let orc: Book = [
        .strike: [
            HeroShout("My hands need work! You'll do!", "Руки ищут работу! Нашли тебя!"),
            HeroShout("Quota: twelve teeth! One!", "Норма: двенадцать зубов! Раз!"),
            HeroShout("Ribs! I like them crunchy!", "Рёбра! Люблю, когда с хрустом!"),
            HeroShout("Soft seam! I'll dig deeper!", "Мягкий пласт! Копаю дальше!"),
            HeroShout("Hold still! You'll spoil the chop!", "Не дёргайся! Отбивная выйдет кривая!"),
        ],
        .crit: [
            HeroShout("You're prettier inside out!", "Наизнанку ты красивее!"),
            HeroShout("Half a shift in one swing!", "Полнормы одним махом!"),
            HeroShout("Head goes aside! Rest in the cart!", "Голову отдельно! Остальное в тачку!"),
        ],
        .hurt: [
            HeroShout("Never slept in my life! Hit harder!", "Всю жизнь без сна! Бей сильнее!"),
            HeroShout("A hole? Good! It was stuffy in there!", "Дырка? Хорошо! А то душно!"),
            HeroShout("My tooth! That was the pretty one!", "Мой зуб! Он был для красоты!"),
            HeroShout("That fixed my back! Same spot again!", "Спину отпустило! Бей туда же!"),
        ],
        .guarded: [
            HeroShout("Was that for me or the fly?", "Ты по мне или по мухе?"),
            HeroShout("Children hold a pick like that!", "Так кирку держат дети!"),
            HeroShout("Off to the mine with you! As a prop!", "В забой тебя! Подпоркой!"),
            HeroShout("Weak! Don't they feed you at home?", "Слабо! Тебя дома не кормят?"),
        ],
        .ahead: [
            HeroShout("Here's a shovel! Dig your own!", "Вот лопата! Яма твоя, копай!"),
            HeroShout("Shift's over! Yours, not mine!", "Конец смены! Твоей, не моей!"),
            HeroShout("You'll make a fine pot of broth!", "Из тебя выйдет хороший холодец!"),
        ],
        .behind: [
            HeroShout("Lie down? Orcs don't know how!", "Лечь? Орки так не умеют!"),
            HeroShout("The arm's still on! By a thread!", "Рука держится! На одной жиле!"),
            HeroShout("That's not blood! I'm sweating!", "Это не кровь! Это я потею!"),
        ],
        .won: [
            HeroShout("Shift done! Mop this up!", "Сдаю смену! Вытрите тут!"),
            HeroShout("Lie there! At least one of us rests!", "Лежи! Хоть кто-то отдохнёт!"),
            HeroShout("Done! Who's next for the cart?", "Готово! Кто следующий в тачку?"),
        ],
        .fallen: [
            HeroShout("Finally! A lie-down!", "Наконец-то! Полежу!"),
            HeroShout("Don't wake me! I've waited all my life!", "Не будить! Всю жизнь этого жду!"),
            HeroShout("But who'll finish my quota?", "А кто докопает мою норму?"),
        ],
    ]

    // MARK: Skeleton

    private static let skeleton: Book = [
        .strike: [
            HeroShout("Dying is easy! So I'm told!", "Умирать легко! Мне так говорили!"),
            HeroShout("Good bones! Shame about the meat!", "Кости хорошие! Мясо лишнее!"),
            HeroShout("Hurts? That's nerves! I have none!", "Больно? Это нервы! У меня их нет!"),
            HeroShout("Lend me your skin! Till tomorrow!", "Одолжи кожу! До завтра!"),
            HeroShout("Ugh, warm! Cool it down!", "Фу, тёплое! Остуди это!"),
        ],
        .crit: [
            HeroShout("There! I can see the skeleton!", "Вот! Уже видно скелет!"),
            HeroShout("I envy you! You can still die!", "Завидую! Ты ещё можешь умереть!"),
            HeroShout("A bit more and we're neighbours!", "Ещё немного, и будем соседи!"),
        ],
        .hurt: [
            HeroShout("It's empty in there! Two hundred years!", "Там пусто! Уже двести лет!"),
            HeroShout("Give that rib back! They're counted!", "Верни ребро! Они все по счёту!"),
            HeroShout("Half the night to put me together!", "Опять полночи себя собирать!"),
            HeroShout("Looking for the heart? Long gone!", "Сердце ищешь? Его давно нет!"),
        ],
        .guarded: [
            HeroShout("Even the worms bit harder!", "Черви и те кусали больнее!"),
            HeroShout("Knock all you like! Nobody's in!", "Стучи, стучи! Дома никого!"),
            HeroShout("My coffin lid was heavier!", "Крышка гроба и та тяжелее!"),
            HeroShout("You threaten me with death? Please do!", "Пугаешь смертью? Меня? Давай!"),
        ],
        .ahead: [
            HeroShout("You'll be slim soon! Down to the bone!", "Скоро похудеешь! До костей!"),
            HeroShout("The skin comes off! You get used to it!", "Кожа сойдёт! Привыкнешь!"),
            HeroShout("There's room beside me! Damp, but quiet!", "Рядом со мной свободно! Сыро, но тихо!"),
        ],
        .behind: [
            HeroShout("Kill me! Please! Still nothing?", "Добей! Ну пожалуйста! Опять никак?"),
            HeroShout("They've buried me before! Three times!", "Меня уже хоронили! Три раза!"),
            HeroShout("Is my head still on? Then go on!", "Голова на месте? Тогда продолжим!"),
        ],
        .won: [
            HeroShout("Lying down? Some have all the luck!", "Лежишь? Везёт же некоторым!"),
            HeroShout("Leave the skull! I need a mug!", "Череп оставь! Будет кружка!"),
            HeroShout("Welcome to the dead! It's crowded!", "Добро пожаловать! У нас тесно!"),
        ],
        .fallen: [
            HeroShout("Not dead again! Damn it!", "Опять не насмерть! Тьфу!"),
            HeroShout("Put me back together! Left to right!", "Соберите меня! Слева направо!"),
            HeroShout("Careful with the jaw! It's still talking!", "Осторожно с челюстью! Она ещё говорит!"),
        ],
    ]

    // MARK: Demon

    private static let demon: Book = [
        .strike: [
            HeroShout("That's from the heart! Yours!", "Это от всего сердца! Твоего!"),
            HeroShout("I beg your pardon! And once more, here!", "Прошу прощения! И вот сюда ещё!"),
            HeroShout("The rite is simple! Liver first!", "Обряд простой! Сначала печень!"),
            HeroShout("Scream louder! They're deaf up there!", "Кричи громче! Наверху глуховаты!"),
            HeroShout("Don't twitch! You'll spoil the pattern!", "Не дёргайся! Испортишь узор!"),
        ],
        .crit: [
            HeroShout("How lovely! It's still beating!", "Какая прелесть! Ещё бьётся!"),
            HeroShout("There goes your soul! Shall I fetch it?", "Душа вышла! Догнать?"),
            HeroShout("The sky was a longer fall! Trust me!", "С неба падать больнее! Поверь!"),
        ],
        .hurt: [
            HeroShout("Not the horn! It's an heirloom!", "Рог не трогать! Он фамильный!"),
            HeroShout("I was dropped from the sky! Try harder!", "Меня с неба роняли! Старайся!"),
            HeroShout("I'll write that down! On your skin!", "Я это запишу! На твоей коже!"),
            HeroShout("Tut! Were you raised by pigs?", "Фи! Тебя свиньи воспитывали?"),
        ],
        .guarded: [
            HeroShout("Was that a blow? Or a bow?", "Это удар? Или поклон?"),
            HeroShout("Charming! Now do it properly!", "Очаровательно! А теперь всерьёз!"),
            HeroShout("That's how we wake our children!", "У нас так будят детей!"),
            HeroShout("Poor thing! Is the arm tired?", "Бедняжка! Рука устала?"),
        ],
        .ahead: [
            HeroShout("A last wish? Denied!", "Последнее желание? Отказано!"),
            HeroShout("Lower! Lower still! That's home!", "Ниже! Ещё ниже! Тут мы и живём!"),
            HeroShout("I'll flay you gently! I promise!", "Кожу сниму бережно! Обещаю!"),
        ],
        .behind: [
            HeroShout("This is part of the rite! Honestly!", "Это часть обряда! Честное слово!"),
            HeroShout("I know how to fall! From great heights!", "Падать я умею! С большой высоты!"),
            HeroShout("That's blue blood! Mind your boots!", "Кровь голубая! Не наступи!"),
        ],
        .won: [
            HeroShout("Pleased to meet you! From the inside!", "Приятно познакомиться! Изнутри!"),
            HeroShout("Don't get up! I know the way out!", "Не провожай! Дорогу знаю!"),
            HeroShout("Wrap up the soul! Dogs get the rest!", "Душу заверните! Остальное псам!"),
        ],
        .fallen: [
            HeroShout("Down again? But of course!", "Опять вниз? Ну разумеется!"),
            HeroShout("The evening is ruined! So is the robe!", "Вечер испорчен! И мантия!"),
            HeroShout("Congratulations! Now wipe your hands!", "Поздравляю! Теперь вытри руки!"),
        ],
    ]

    // MARK: Beastfolk (`dogfolk`)

    private static let beastfolk: Book = [
        .strike: [
            HeroShout("You smell of fear! And onions!", "Ты пахнешь страхом! И луком!"),
            HeroShout("A piece fell off! It's mine!", "Кусок отвалился! Чур, мой!"),
            HeroShout("A marrow bone! My favourite!", "Мозговая косточка! Обожаю!"),
            HeroShout("I'll bury this bit! For winter!", "Это я закопаю! На зиму!"),
            HeroShout("Run! It tastes better that way!", "Беги! Так вкуснее!"),
        ],
        .crit: [
            HeroShout("It's dripping! A bowl! Where's my bowl?", "Потекло! Миску! Где моя миска?"),
            HeroShout("Down to the bone! The best part!", "До кости! Самое вкусное!"),
            HeroShout("The forest won't have you! I will!", "Лес тебя не возьмёт! Я возьму!"),
        ],
        .hurt: [
            HeroShout("Quiet! You'll wake the fleas!", "Тише! Блох разбудишь!"),
            HeroShout("The tail! That costs extra!", "Хвост! За хвост доплата!"),
            HeroShout("It's nothing! I'll lick it better!", "Ерунда! Оближу, и пройдёт!"),
            HeroShout("That was my best claw!", "Это был мой лучший коготь!"),
        ],
        .guarded: [
            HeroShout("A blind pup hits harder!", "Слепой щенок бьёт сильнее!"),
            HeroShout("Is that a bite or a bark?", "Ты кусаешь или лаешь?"),
            HeroShout("Is that a stick? Throw it further!", "Это палка? Кидай подальше!"),
            HeroShout("My hide didn't even itch!", "Даже шкура не зачесалась!"),
        ],
        .ahead: [
            HeroShout("Don't go cold! Warm tastes better!", "Не остывай! Тёплое вкуснее!"),
            HeroShout("I'm carving you up! Who wants ears?", "Уже делю тебя! Кому уши?"),
            HeroShout("You smell like supper!", "Пахнешь ужином!"),
        ],
        .behind: [
            HeroShout("I'm limping! The fleas are fine!", "Хромаю! Зато блохи целы!"),
            HeroShout("A wounded beast bites twice!", "Раненый зверь кусает дважды!"),
            HeroShout("Still got one paw! One's enough!", "Лапа ещё есть! Одной хватит!"),
        ],
        .won: [
            HeroShout("Supper's ready! Everybody, come eat!", "Ужин готов! Все к столу!"),
            HeroShout("I'll bury you! And forget where!", "Закопаю! И забуду где!"),
            HeroShout("That was tasty! Any seconds?", "Вкусно было! Добавка есть?"),
        ],
        .fallen: [
            HeroShout("Fleas! Save yourselves! Go!", "Блохи! Спасайтесь! Без меня!"),
            HeroShout("I smell the forest! And old fish!", "Чую лес! И тухлую рыбу!"),
            HeroShout("Bury me deep! Or I'll dig out!", "Заройте глубже! А то выкопаюсь!"),
        ],
    ]
}
