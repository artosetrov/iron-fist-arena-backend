//
//  HeroShouts.swift
//  Hexbound
//
//  What heroes shout in a duel (Art, 2026-12-30: "so that the heroes also shout all sorts of
//  foul lines, with black humour, depending on who strikes and who is winning").
//  When they shout and who: `HeroShouter`.
//
//  A threat, a body, a grim last word. The first set told its horrors as shopkeepers' jokes, and
//  Art turned it down the same day: "boring, too positive, too soft, it has to be more brutal".
//  Each race hates in a way of its own:
//    human     spite: your teeth, your guts, your face in the mud
//    orc       weight: boots, bones, skulls; he will beat you with your own arm
//    skeleton  the living make him sick: he is cold, he wants the skin, he has been killed before
//    demon     a hangman who enjoys it: scream louder, slowly, you will die twice
//    beastfolk hunger: throat, belly, liver; alive tastes better
//  The two languages need not say the same thing, only as bad a one for the same moment.
//
//  Rules for a new line: 40 letters at most (it has to be read in the middle of a blow), two or
//  three short cries, the worst of them last (it stands in red). Foul words yes (мразь, падаль,
//  сдохни, жрать), obscene ones no; no jokes over a counter, no church, no words of our own time.
//  In Russian neither the one who shouts nor the one shouted at may show a sex: no «я забыл», no
//  «ты пришёл». `flesh: true` = it is about the other one's skin, guts or blood, or his dying for
//  the first time: a skeleton does not hear it. Two lines of every kind must be fit for one.
//  A new or changed line is silent until it is recorded: `scripts/npc_voice/hero_shouts.py`.
//

import Foundation

/// What has just happened to the one who shouts.
enum ShoutMoment: String, CaseIterable {
    /// His blow went through with a rune in it; it was a crit.
    case strike, crit
    /// Such a blow went through him; his guard held, thanks to a rune or against a crit.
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
    /// Only for somebody with skin and guts.
    let needsFlesh: Bool

    init(_ english: String, _ russian: String, flesh: Bool = false) {
        self.english = english
        self.russian = russian
        needsFlesh = flesh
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

    // MARK: Human: spite

    private static let human: Book = [
        .strike: [
            HeroShout("Eat your own teeth!", "Жри свои зубы!"),
            HeroShout("Hold your guts! They're coming out!", "Кишки держи! Вываливаются!", flesh: true),
            HeroShout("Face in the mud! That's your place!", "Рожей в грязь! Там твоё место!"),
            HeroShout("Drink your own blood! All of it!", "Хлебай свою кровь! До дна!", flesh: true),
            HeroShout("Squeal! That's how pigs die!", "Визжи! Так подыхают свиньи!"),
        ],
        .crit: [
            HeroShout("Hear that crunch? That was you!", "Слышишь хруст? Это твои кости!"),
            HeroShout("Choke on it, carrion!", "Захлебнись, падаль!", flesh: true),
            HeroShout("Your back's in two! Now crawl!", "Хребет пополам! Теперь ползай!"),
        ],
        .hurt: [
            HeroShout("Blood? I wash my face in it!", "Кровь? Я ею умываюсь!"),
            HeroShout("Cut deeper, you filth!", "Режь глубже, мразь!"),
            HeroShout("For that I'll rip out your tongue!", "За это вырву тебе язык!", flesh: true),
            HeroShout("That all? The dead hit harder!", "Мало! Мёртвые бьют больнее!"),
        ],
        .guarded: [
            HeroShout("Want those arms off? You don't use them!", "Отрубить тебе руки? Всё равно лишние!"),
            HeroShout("You hit like a corpse! You'll be one!", "Бьёшь, как труп! Сейчас им станешь!", flesh: true),
            HeroShout("Missed, you louse! My turn!", "Мимо, гнида! Моя очередь!"),
            HeroShout("I spit on your blow! And your grave!", "Плюю на твой удар! И на могилу!"),
        ],
        .ahead: [
            HeroShout("Crawl! I like it when they crawl!", "Ползи! Люблю, когда ползут!"),
            HeroShout("On your knees! Easier to chop!", "На колени! Так удобнее рубить!"),
            HeroShout("Beg for mercy! I'll kill you anyway!", "Проси пощады! Всё равно убью!"),
        ],
        .behind: [
            HeroShout("I'll die with your throat in my teeth!", "Сдохну с твоим горлом в зубах!", flesh: true),
            HeroShout("My guts can wait! You first!", "Кишки подберу потом! Сначала ты!"),
            HeroShout("One hand left! Enough to choke you!", "Одной рукой придушу! Мне хватит!"),
        ],
        .won: [
            HeroShout("Head on a spike! Pigs get the rest!", "Голову на кол! Остальное свиньям!"),
            HeroShout("No grave for you! Rot right here!", "Могилы не будет! Сгниёшь тут!", flesh: true),
            HeroShout("Done! Scrape that off the floor!", "Готово! Соскребите это с пола!"),
        ],
        .fallen: [
            HeroShout("I'll be waiting below! With a knife!", "Жду тебя внизу! С ножом!"),
            HeroShout("You'll see me in your sleep, scum!", "Я тебе ещё приснюсь, мразь!"),
            HeroShout("A curse on your blood!", "Будь проклята твоя кровь!", flesh: true),
        ],
    ]

    // MARK: Orc: weight

    private static let orc: Book = [
        .strike: [
            HeroShout("Brains on my boot! Yours!", "Мозги на сапоге! Твои!", flesh: true),
            HeroShout("Ribs to splinters!", "Рёбра в труху!"),
            HeroShout("Meat! Bone! Mud! That's all you are!", "Мясо! Кости! Грязь! Это всё ты!", flesh: true),
            HeroShout("Your skull's cracking! Once more!", "Череп трещит! Ещё удар!"),
            HeroShout("Crush! Crush! Crush!", "Топчу! Топчу! Топчу!"),
        ],
        .crit: [
            HeroShout("I'll beat you dead with your own arm!", "Руку вырву и ею добью!"),
            HeroShout("In half! And in half again!", "Пополам! И ещё раз пополам!"),
            HeroShout("I'll squash you like a louse!", "Раздавлю, как вошь!"),
        ],
        .hurt: [
            HeroShout("Hit me again! Then it's my turn!", "Бей ещё! Потом моя очередь!"),
            HeroShout("Stuck in me? I'll take the arm as well!", "Застряло? Вырву вместе с рукой!"),
            HeroShout("Pain? I eat it for breakfast!", "Боль? Я ею завтракаю!"),
            HeroShout("Now you die slowly!", "Теперь ты сдохнешь медленно!"),
        ],
        .guarded: [
            HeroShout("Break your arms on me! I'll do the legs!", "Сломай об меня руки! Ноги сломаю я!"),
            HeroShout("Weak! Now give me your head!", "Слабо! Дай сюда свою башку!"),
            HeroShout("A gnat! I'll smear you!", "Комар! Размажу!"),
            HeroShout("My shield's harder than your neck!", "Мой щит крепче твоей шеи!"),
        ],
        .ahead: [
            HeroShout("Still breathing? My mistake!", "Ещё дышишь? Недоработка!", flesh: true),
            HeroShout("Lie down! Easier to stomp!", "Ложись! Топтать удобнее!"),
            HeroShout("Give me your neck! My hands are itching!", "Шею подставь! Руки чешутся!"),
        ],
        .behind: [
            HeroShout("No blood left! I fight on hate!", "Крови нет! Дерусь на злобе!"),
            HeroShout("Kill me! Or I'll eat you alive!", "Убей! Или сожру живьём!", flesh: true),
            HeroShout("Not enough holes in me! Not enough!", "Мало во мне дыр! Мало!"),
        ],
        .won: [
            HeroShout("Just a wet spot! Wipe it up!", "Мокрое место! Вытирайте!", flesh: true),
            HeroShout("The skull's mine! I'll drink from it!", "Череп мой! Буду из него пить!"),
            HeroShout("Who else wants to die?", "Кто ещё хочет сдохнуть?"),
        ],
        .fallen: [
            HeroShout("I die standing! You'll die crawling!", "Умираю стоя! Ты сдохнешь лёжа!"),
            HeroShout("Not enough blood! Not enough!", "Мало крови! Мало!"),
            HeroShout("Under the dirt? I'll still get you!", "В землю? Я и там вас достану!"),
        ],
    ]

    // MARK: Skeleton: the living make him sick

    private static let skeleton: Book = [
        .strike: [
            HeroShout("Give me your skin! I'm cold!", "Сниму с тебя кожу! Мне холодно!", flesh: true),
            HeroShout("Die! I managed it!", "Сдохни! У меня же получилось!"),
            HeroShout("Off with the meat! The bones are mine!", "Мясо долой! Кости мне!", flesh: true),
            HeroShout("To dust with you! To dirt! To nothing!", "В прах тебя! В пыль! В ничто!"),
            HeroShout("Warm heart? Rip it out! Let it cool!", "Тёплое сердце? Вырву! Остынет!", flesh: true),
        ],
        .crit: [
            HeroShout("There's the skull! Yours!", "Вот и череп показался! Твой!", flesh: true),
            HeroShout("Into the ground alive! To the worms!", "Живьём в землю! К червям!"),
            HeroShout("Guts out! The dead don't need them!", "Кишки наружу! Мёртвым не нужны!", flesh: true),
            HeroShout("One more sack of bones!", "Ещё один мешок с костями!"),
        ],
        .hurt: [
            HeroShout("I've been killed before! By better!", "Меня уже убивали! Лучше тебя!"),
            HeroShout("Strike! There's nothing left to hurt!", "Бей! Тут нечему болеть!"),
            HeroShout("Break a rib! I'll stick it in you!", "Сломай ребро! Я воткну его в тебя!"),
            HeroShout("You threaten me with death? I eat it!", "Смертью пугаешь? Я её жру!"),
        ],
        .guarded: [
            HeroShout("The worms bit harder!", "Черви кусали злее!"),
            HeroShout("A living hand! It'll drop off soon!", "Живая рука! Скоро отвалится!", flesh: true),
            HeroShout("Missed! Death has better aim!", "Мимо! Смерть бьёт точнее!"),
            HeroShout("You knock like dirt on a lid!", "Стучишь, как земля о крышку!"),
        ],
        .ahead: [
            HeroShout("I smell rot! That's you already!", "Чую гниль! Это уже ты!"),
            HeroShout("I'll bury you alive! Scream into dirt!", "Закопаю живьём! Ори в землю!"),
            HeroShout("The dead are waiting! They're hungry!", "Мёртвые ждут! Они голодные!"),
        ],
        .behind: [
            HeroShout("I'll fall apart! Down your throat!", "Рассыплюсь! Тебе в глотку!"),
            HeroShout("Break it all! My teeth will finish you!", "Ломай всё! Зубами догрызу!"),
            HeroShout("Kill me! It's not my first time!", "Убей! Мне не впервой!"),
        ],
        .won: [
            HeroShout("Lie there! You'll be like me soon!", "Лежи! Скоро станешь, как я!", flesh: true),
            HeroShout("Eyes for the crows! The rest is mine!", "Глаза воронам! Остальное мне!", flesh: true),
            HeroShout("Silence! At last! Silence!", "Тишина! Наконец-то тишина!"),
            HeroShout("Into the pit! Dirt in your teeth!", "В яму! И земли в зубы!"),
        ],
        .fallen: [
            HeroShout("Kill me a hundred times! I'll be back!", "Убей хоть сто раз! Вернусь!"),
            HeroShout("Back in the pit? Wait for me at night!", "Опять в яму? Жди меня ночью!"),
            HeroShout("Dust! Breathe me in! Choke!", "Прах! Дыши мной! Давись!"),
        ],
    ]

    // MARK: Demon: he enjoys it

    private static let demon: Book = [
        .strike: [
            HeroShout("Scream louder! I like it!", "Ори громче! Мне это нравится!"),
            HeroShout("Slowly! So it reaches the bone!", "Медленно! Чтобы дошло до костей!"),
            HeroShout("I'll peel you! Then put it back on!", "Кожу сдеру и натяну обратно!", flesh: true),
            HeroShout("Burn! Fat burns well!", "Гори! Жир хорошо горит!", flesh: true),
            HeroShout("Cry! I drink the tears as well!", "Плачь! Слёзы я тоже пью!"),
        ],
        .crit: [
            HeroShout("Your heart! Still beating! Squeeze!", "Сердце в руке! Ещё бьётся! Давлю!", flesh: true),
            HeroShout("I'll open you from throat to belly!", "Вспорю от горла до самого низа!", flesh: true),
            HeroShout("Your soul's tearing! Hear it rip?", "Душа рвётся! Слышишь треск?"),
            HeroShout("Bone by bone! I'm in no hurry!", "Ломаю по косточке! Не спеша!"),
        ],
        .hurt: [
            HeroShout("For that you'll die twice!", "За это ты умрёшь дважды!"),
            HeroShout("I'll remember that! And carve it on you!", "Запомню! И вырежу на тебе!"),
            HeroShout("My blood boils! Burn in it!", "Моя кровь кипит! Обожгись!"),
            HeroShout("It hurts? Yours will hurt more!", "Мне больно? Тебе будет хуже!"),
        ],
        .guarded: [
            HeroShout("Pathetic meat! Again!", "Жалкое мясо! Ещё раз!", flesh: true),
            HeroShout("Strike! I'm counting! Threefold back!", "Бей! Я считаю! Верну втрое!"),
            HeroShout("Shaking? You should be!", "Дрожишь? Правильно!"),
            HeroShout("A miss! Pay for it in skin!", "Промах! Плати кожей!", flesh: true),
        ],
        .ahead: [
            HeroShout("Kill you? Not yet! I'll break you first!", "Убить? Рано! Сначала сломаю!"),
            HeroShout("Call for help! I'll listen!", "Зови на помощь! Я послушаю!"),
            HeroShout("I won't let you die! Beg better!", "Смерти не дам! Проси лучше!"),
        ],
        .behind: [
            HeroShout("I'll burn! With you in my claws!", "Сгорю, но с тобой в когтях!"),
            HeroShout("I'll drag you down by the guts!", "Утащу тебя вниз за кишки!", flesh: true),
            HeroShout("Down! Where I grow stronger!", "Вниз! Туда, где я сильнее!"),
        ],
        .won: [
            HeroShout("Body's dead! The soul's still screaming!", "Тело псам! Душа ещё орёт!"),
            HeroShout("Die! And then we start again!", "Умри! А потом начнём сначала!"),
            HeroShout("This one's used up! Bring me another!", "Кончилось! Дайте ещё тело!"),
        ],
        .fallen: [
            HeroShout("We'll meet below! It's all mine there!", "Внизу встретимся! Там всё моё!"),
            HeroShout("Breathe my ash! And die of it!", "Пепел мой вдохнёшь и сдохнешь!"),
            HeroShout("Remember my voice! It'll come for you!", "Запомни мой голос! Он придёт!"),
        ],
    ]

    // MARK: Beastfolk: hunger

    private static let beastfolk: Book = [
        .strike: [
            HeroShout("The meat's screaming! Good meat!", "Мясо орёт! Вкусное мясо!", flesh: true),
            HeroShout("Throat! Give me your throat!", "Горло! Дай сюда горло!", flesh: true),
            HeroShout("Tear! Gnaw! Break! Devour!", "Рвать! Грызть! Ломать! Жрать!"),
            HeroShout("You crunch! Give me another bone!", "Хрустишь! Дай ещё кость!"),
            HeroShout("You're bleeding! You won't get far!", "Кровь пошла! Теперь не уйдёшь!", flesh: true),
        ],
        .crit: [
            HeroShout("Got your face! Chewing it!", "Лицо снято! Жую!", flesh: true),
            HeroShout("Torn off! Swallowed!", "Вырвано! Проглочено!"),
            HeroShout("Belly's open! Time to feed!", "Брюхо вскрыто! Теперь жрать!", flesh: true),
            HeroShout("Bone's cracked! The marrow's mine!", "Кость треснула! Мозг мой!"),
        ],
        .hurt: [
            HeroShout("Blood! Mine! Tastes good too!", "Кровь! Моя! Тоже вкусная!"),
            HeroShout("For my tail I'll bite off your legs!", "За хвост отгрызу тебе ноги!"),
            HeroShout("Wounds make me angry! Run!", "Рана злит! Беги!"),
            HeroShout("That hurt! Now I'll kill and eat you!", "Больно! Теперь убью и съем!"),
        ],
        .guarded: [
            HeroShout("A stick? I'll snap it! And the arm!", "Палка? Сломаю! И руку тоже!"),
            HeroShout("You missed! My teeth won't!", "Промах! А у меня зубы!"),
            HeroShout("You can't pierce my hide! Yours is thin!", "Шкуру не пробить! А твою легко!"),
            HeroShout("You stink of fear! My mouth's watering!", "Воняешь страхом! Аж слюна пошла!"),
        ],
        .ahead: [
            HeroShout("Run! I'll give you three steps!", "Беги! Дам тебе три шага!"),
            HeroShout("I'll start at the belly! It's softer!", "Начну с живота! Там мягче!", flesh: true),
            HeroShout("Don't die yet! Alive tastes better!", "Не подыхай! Живое вкуснее!", flesh: true),
            HeroShout("Whining? Good! Food always whines!", "Скулишь? Правильно! Еда скулит!"),
        ],
        .behind: [
            HeroShout("No paw! Still got teeth!", "Лапы нет! Зубы есть!"),
            HeroShout("A wounded beast eats first!", "Раненый зверь жрёт первым!"),
            HeroShout("I'll die! But I'll die fed!", "Сдохну! Но сначала нажрусь!"),
        ],
        .won: [
            HeroShout("My meat! Stay back!", "Моё мясо! Не подходи!", flesh: true),
            HeroShout("Down to the bones! Then the bones!", "До костей! А потом и кости!"),
            HeroShout("Liver's mine! Guts for the pups!", "Печень мне! Кишки щенкам!", flesh: true),
            HeroShout("I'll bury the bones! For the winter!", "Закопаю кости! Достану зимой!"),
        ],
        .fallen: [
            HeroShout("The pack will come! The pack will feed!", "Стая придёт! Стая сожрёт!"),
            HeroShout("I'll smell you out! Even from the grave!", "Чую тебя! И под землёй учую!"),
            HeroShout("Don't touch my carcass! It bites!", "Не трогай тушу! Укушу!"),
        ],
    ]
}
