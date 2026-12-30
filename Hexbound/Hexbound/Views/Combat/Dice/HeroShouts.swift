//
//  HeroShouts.swift
//  Hexbound
//
//  What heroes shout in a duel (Art, 2026-12-30: "so that the heroes also shout all sorts of
//  foul lines, with black humour, depending on who strikes and who is winning").
//  When they shout and who: `HeroShouter`.
//
//  A horror told in the bored voice of a trade: that is the joke (Art chose it out of three kinds
//  the same day). Each race has its trade:
//    human     a robber out of a back alley: feels you for a liver, likes your boots
//    orc       a butcher behind his counter: weighs, wraps, and sells himself too; says «вы»
//    skeleton  an undertaker who has been buried himself: oak or pine, your nails or ours
//    demon     a doctor: does it hurt here, breathe in, no more complaints
//    beastfolk a cook, and a hungry dog with fleas: you are underdone
//  One line in twenty is a nursery rhyme gone bad: pat-a-cake, home base, this little piggy. The
//  two languages need not tell the same joke, only one of the same trade for the same moment.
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

    // MARK: Human: a robber out of a back alley

    private static let human: Book = [
        .strike: [
            HeroShout("Got a liver on you? Mind if I look?", "Печень есть? А если найду?"),
            HeroShout("What street you from? Not any more!", "Ты с какой улицы? Уже ни с какой!"),
            HeroShout("Jump! What's that jingle? Your ribs?", "Попрыгай! Что звенит? Рёбра?"),
            HeroShout("Hand over a kidney! Keep the spare!", "Гони почку! Вторую себе оставь!"),
            HeroShout("Three, four! Teeth on the floor!", "Три, четыре, пять! Зубы собирать!"),
        ],
        .crit: [
            HeroShout("Got a smoke? No? I'll take the lungs!", "Закурить нет? Давай лёгкие!"),
            HeroShout("Your money or your life? Why not both?", "Кошелёк или жизнь? Беру всё!"),
            HeroShout("Ooh, a spine! A long one! Mine now!", "О, позвоночник! Длинный! Беру!"),
        ],
        .hurt: [
            HeroShout("Hold on! I'm the one robbing here!", "Стоп! Вообще-то граблю тут я!"),
            HeroShout("My tooth! The gold one! Nobody move!", "Мой зуб! Золотой! Никому не двигаться!"),
            HeroShout("Not the face! I need it for work!", "По роже? Она у меня рабочая!"),
            HeroShout("That's my blood! You owe me a shirt!", "Это моя кровь! С тебя рубаха!"),
        ],
        .guarded: [
            HeroShout("Is that a punch or a handshake?", "Ты бьёшь или здороваешься?"),
            HeroShout("Again! I'll look away! To be fair!", "Ещё раз! Я отвернусь, чтобы честно!"),
            HeroShout("Wrong pocket! The purse is over here!", "Мимо! Кошелёк в другом кармане!"),
            HeroShout("Teeth too tight? I'll make some room!", "Зубы жмут? Сейчас будет просторно!"),
        ],
        .ahead: [
            HeroShout("Got a will? Write me in!", "Завещание есть? Впиши меня!"),
            HeroShout("Ma know where you are? She never will!", "Мама знает, где ты? Уже не узнает!"),
            HeroShout("Mind the boots! They're mine next!", "Сапоги не пачкай! Мне в них ходить!"),
        ],
        .behind: [
            HeroShout("Easy! My arm's round here somewhere!", "Спокойно! Рука где-то тут!"),
            HeroShout("Let me catch my breath! Seen my lungs?", "Дай отдышусь! Где мои лёгкие?"),
            HeroShout("I can't die! I owe half the town!", "Мне умирать нельзя! Я в долгах!"),
        ],
        .won: [
            HeroShout("Get up! Oh. Right. With what?", "Вставай! А, да. Нечем!"),
            HeroShout("Nothing personal! I liked the boots!", "Ничего личного! Сапоги понравились!"),
            HeroShout("No witnesses! There was one. You!", "Свидетелей нет! Был один! Ты!"),
        ],
        .fallen: [
            HeroShout("Let's split up! Legs right, me left!", "Расходимся! Ноги направо, я налево!"),
            HeroShout("Don't tell mother! She bet against me!", "Маме не говорите! Она ставила против!"),
            HeroShout("The boots were on credit! You pay now!", "Сапоги были в долг! Теперь плати ты!"),
        ],
    ]

    // MARK: Orc: a butcher behind his counter

    private static let orc: Book = [
        .strike: [
            HeroShout("One piece, or shall I slice it?", "Вам куском или порезать?"),
            HeroShout("Fresh! It was running a minute ago!", "Свежее! Только что бегало!"),
            HeroShout("Ribs! Get your ribs! Still warm!", "Рёбрышки! Кому рёбрышки? Ещё тёплые!"),
            HeroShout("Fillet goes here! Screaming goes there!", "Филе сюда! Крики туда!"),
            HeroShout("Bones in is cheaper! Want them out?", "С костями дешевле! Вынуть?"),
        ],
        .crit: [
            HeroShout("It's a bit over! Shall I leave it?", "Вышло чуть больше! Оставить?"),
            HeroShout("Half a pound! By eye! Your eye!", "Полфунта! На глаз! В глаз!"),
            HeroShout("Pat-a-cake, pat-a-cake, butcher's man!", "Ладушки, ладушки! Где рука? У бабушки!"),
        ],
        .hurt: [
            HeroShout("No squeezing! Buy it first!", "Не мять! Сначала купите!"),
            HeroShout("That's not for sale! That's my arm!", "Это не продаётся! Это моё плечо!"),
            HeroShout("Oi! There's a line! Get in it!", "Эй! Куда без очереди?"),
            HeroShout("Not me! I'm all gristle!", "Меня не берите! Там одни жилы!"),
        ],
        .guarded: [
            HeroShout("That's no way to tenderize!", "Мясо так не отбивают!"),
            HeroShout("Was that for the fly? Thank you!", "Это вы муху? Вот спасибо!"),
            HeroShout("That knife? For butter, maybe!", "Таким ножом только масло мазать!"),
            HeroShout("Blunt! The blade or the brain?", "Что тут тупое? Топор или голова?"),
        ],
        .ahead: [
            HeroShout("Want the head? Makes a lovely broth!", "Голову брать будете? На холодец!"),
            HeroShout("Don't go off! You're not sold yet!", "Не тухни! Ещё не продано!"),
            HeroShout("Last breath! Half price!", "Последний вздох! Отдаю за полцены!"),
        ],
        .behind: [
            HeroShout("Shop's open! It's just leaking a bit!", "Лавка открыта! Просто подтекает!"),
            HeroShout("That's not my blood! Fine, it is!", "Это не моя кровь! Ладно, моя!"),
            HeroShout("Who took my leg? Pay for it!", "Кто взял мою ногу? Платите!"),
        ],
        .won: [
            HeroShout("Thank you, come again! Take your legs!", "Спасибо за покупку! Ноги не забудьте!"),
            HeroShout("Shall I wrap it? Or eating here?", "Завернуть? Или тут съедите?"),
            HeroShout("Sold out! Only ears left!", "Всё разобрали! Остались уши!"),
        ],
        .fallen: [
            HeroShout("Shop's closed! It all leaked out!", "Закрыто! Всё уже вытекло!"),
            HeroShout("No mincing me! Make it a roast!", "На фарш не надо! Лучше на жаркое!"),
            HeroShout("Don't let me go cheap!", "Дёшево меня не отдавайте!"),
        ],
    ]

    // MARK: Skeleton: an undertaker, buried before

    private static let skeleton: Book = [
        .strike: [
            HeroShout("Stand straight! I'm measuring you!", "Стой ровно! Снимаю мерку!"),
            HeroShout("Oak or pine for you?", "Тебе дуб или сосну?"),
            HeroShout("Your own nails? Or ours?", "Гвозди свои? Или наши?"),
            HeroShout("The box is one size! So we'll trim!", "Гроб один размер! Лишнее отрежем!"),
            HeroShout("First shovelful's free!", "Первая лопата бесплатно!"),
        ],
        .crit: [
            HeroShout("Splendid! A shorter box will do!", "Отлично! Гроб нужен короче!"),
            HeroShout("We'll bury you in two places!", "Хоронить будем в двух местах!"),
            HeroShout("That'll do! Bring the lid!", "Можно закрывать! Несите крышку!"),
        ],
        .hurt: [
            HeroShout("I've been buried! Didn't care for it!", "Меня уже хоронили! Не понравилось!"),
            HeroShout("Give that rib back! They're counted!", "Верни ребро! Они все по счёту!"),
            HeroShout("Careful! I'm fresh out of the grave!", "Аккуратнее! Я только из могилы!"),
            HeroShout("Kill me? Get in line! Behind the worms!", "Убить? Встань в очередь! За червями!"),
        ],
        .guarded: [
            HeroShout("Coffin lids get hit harder than that!", "Крышку и ту забивают сильнее!"),
            HeroShout("Home base! You can't touch me!", "Чур, я в домике!"),
            HeroShout("Missed! Nothing in there! Never was!", "Мимо! Там и при жизни пусто было!"),
            HeroShout("I've seen better fights at a wake!", "На поминках и то дерутся злее!"),
        ],
        .ahead: [
            HeroShout("What goes on the stone? Keep it short!", "Что писать на плите? Только коротко!"),
            HeroShout("Ready or not, here comes the lid!", "Кто не спрятался, тому крышка!"),
            HeroShout("The hole's dug! We're waiting on you!", "Яма готова! Ждём только тебя!"),
        ],
        .behind: [
            HeroShout("Half of me is home already! In the hole!", "Половина меня уже дома! В яме!"),
            HeroShout("Dying's easy! By the third time!", "Умирать не страшно! В третий раз!"),
            HeroShout("Is my head still on? Then go on!", "Голова на месте? Тогда продолжим!"),
        ],
        .won: [
            HeroShout("Sleep tight! With a rock on top!", "Земля тебе пухом! И камень сверху!"),
            HeroShout("We'll tell the family you're asleep!", "Родным скажем, что спишь!"),
            HeroShout("Lie down! If you wake up, knock!", "Лежи! Проснёшься, постучи!"),
        ],
        .fallen: [
            HeroShout("Same as last time! No flowers!", "Мне как в прошлый раз! Без цветов!"),
            HeroShout("Home base! The wooden one!", "Я в домике! В деревянном!"),
            HeroShout("Put me back together! Left to right!", "Соберите меня! Слева направо!"),
        ],
    ]

    // MARK: Demon: a doctor

    private static let demon: Book = [
        .strike: [
            HeroShout("Does it hurt here? And now?", "Тут болит? А теперь?"),
            HeroShout("Doesn't hurt? Give it a moment!", "Не болит? Подожди! Дойдёт!"),
            HeroShout("Say aaah! Louder! There we are!", "Скажи а-а-а! Громче! Вот так!"),
            HeroShout("Too much blood! Let's let some out!", "Кровь лишняя! Сейчас выпустим!"),
            HeroShout("Kiss it better? With a hot iron!", "У кошки боли! У собаки! У тебя отвались!"),
        ],
        .crit: [
            HeroShout("Breathe in! Hold it! For good!", "Вдохни! Не дыши! Совсем!"),
            HeroShout("There, it's off! Now, what hurt?", "Отрезали! А что болело?"),
            HeroShout("You do have a heart! Want to see?", "Сердце есть! Показать?"),
        ],
        .hurt: [
            HeroShout("An autopsy? Too soon! I'm still talking!", "Вскрытие? Рано! Я ещё говорю!"),
            HeroShout("Steady hand! Ever tried surgery?", "Рука лёгкая! Может, в лекари?"),
            HeroShout("Careful! You'll bend the scalpel!", "Осторожно! Скальпель погнёшь!"),
            HeroShout("Bleeding me? How kind! I was due!", "Кровь пустили? Спасибо! Давно пора!"),
        ],
        .guarded: [
            HeroShout("Missed! The liver's on the other side!", "Мимо! Печень с другой стороны!"),
            HeroShout("Shaky hands! Drink more!", "Рука дрожит! Пей больше!"),
            HeroShout("That's not a cut! That's a tickle!", "Так не режут! Так чешут!"),
            HeroShout("Weak pulse! Yours, not mine!", "Пульс слабый! У тебя, не у меня!"),
        ],
        .ahead: [
            HeroShout("You'll live! Three minutes or so!", "Жить будешь! Минуты три!"),
            HeroShout("Too late to heal! Too soon to open up!", "Лечить поздно! Вскрывать рано!"),
            HeroShout("You look awful! That's good!", "Плохо выглядишь! Это хорошо!"),
        ],
        .behind: [
            HeroShout("It's nothing! Leeches! All of them!", "Пустяки! Где подорожник? Побольше!"),
            HeroShout("Half a bucket left in me! Plenty!", "Крови ещё полведра! Хватит!"),
            HeroShout("My diagnosis? I'm being stabbed!", "Диагноз? Меня режут!"),
        ],
        .won: [
            HeroShout("No more complaints! Next!", "Не жалуется! Следующий!"),
            HeroShout("Cured! Nothing will ever hurt again!", "Вылечили! Больше ничего не болит!"),
            HeroShout("At least the teeth were healthy!", "Зато зубы были здоровые!"),
        ],
        .fallen: [
            HeroShout("Time of death? Right about now!", "Всё! До свадьбы не заживёт!"),
            HeroShout("Who'll treat me now? Me?", "Кто теперь меня вылечит? Я?"),
            HeroShout("Now you may do the autopsy!", "Вот теперь вскрывайте!"),
        ],
    ]

    // MARK: Beastfolk (`dogfolk`): a cook, and a dog

    private static let beastfolk: Book = [
        .strike: [
            HeroShout("Hold still! You'll make the meat tough!", "Не дёргайся! Мясо станет жёстким!"),
            HeroShout("My onions! Your tears!", "Лук мой! Слёзы твои!"),
            HeroShout("Cutlet! One more whack! Thinner!", "Отбивная! Ещё разок! Тоньше!"),
            HeroShout("Salt in the wound! And some pepper!", "Соль на рану! И перчику!"),
            HeroShout("Skin off! It tastes bitter!", "Кожицу снимаем! Она горчит!"),
        ],
        .crit: [
            HeroShout("Rare! Just how I like it!", "С кровью! Как я люблю!"),
            HeroShout("Giblets on the side! For the gravy!", "Потроха отдельно! На подливу!"),
            HeroShout("The juice! A bowl! Where's my bowl?", "Сок пошёл! Миску! Где моя миска?"),
        ],
        .hurt: [
            HeroShout("No salt! I'm still running!", "Не солить! Я ещё бегаю!"),
            HeroShout("You don't eat the cook! The cook eats!", "Повара не едят! Повар ест!"),
            HeroShout("Quiet! You'll wake the fleas!", "Тише! Блох разбудишь!"),
            HeroShout("Tails don't go in soup! Give it back!", "Хвост в суп не кладут! Отдай!"),
        ],
        .guarded: [
            HeroShout("You couldn't crack an egg!", "Так и яйцо не разобьёшь!"),
            HeroShout("Is that a stick? Throw it further!", "Это палка? Кидай подальше!"),
            HeroShout("What's that? A ladle?", "Чем бьёшь? Половником?"),
            HeroShout("Undercooked! Do it again!", "Недожарено! Ещё раз!"),
        ],
        .ahead: [
            HeroShout("Don't die yet! You're still raw!", "Не спеши умирать! Ещё сыровато!"),
            HeroShout("Favourite dish? You're about to be it!", "Любимое блюдо есть? Будешь им!"),
            HeroShout("You smell like supper!", "Пахнешь ужином!"),
        ],
        .behind: [
            HeroShout("Don't eat me! I've got fleas!", "Меня не ешь! Я с блохами!"),
            HeroShout("This little piggy fell off!", "Море волнуется раз! Кишки волнуются два!"),
            HeroShout("Still got one paw! One's enough!", "Лапа ещё есть! Одной хватит!"),
        ],
        .won: [
            HeroShout("Supper is served! It's you!", "Кушать подано! Это ты!"),
            HeroShout("I'll bury you! And forget where!", "Закопаю! И забуду где!"),
            HeroShout("Tasty! Any seconds?", "Вкусно было! Добавка есть?"),
        ],
        .fallen: [
            HeroShout("Turn me over! This side's done!", "Переверните! Тут уже готово!"),
            HeroShout("Fleas! Save yourselves! Go!", "Блохи! Спасайтесь! Без меня!"),
            HeroShout("Bury me deep! Or I'll dig out!", "Заройте глубже! А то выкопаюсь!"),
        ],
    ]
}
