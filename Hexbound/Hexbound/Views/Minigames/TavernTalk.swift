import Foundation

// MARK: - What is said in the tavern

/// Everyone in the tavern and every thing that can be touched there, in talk (`NPCTalkPanel`).
/// Canon of the prototype "Таверна" v3 (2026-12-27): Grotmund behind the bar, Gretta with her
/// lantern, Thorgul between shifts, Sir Osric by the fire, the Thief on his sacks, Mort on the
/// stairs with his box. Things speak through the narrator, from their page in the Book.
///
/// English is the key of every line, as in the city's talk; `t(_:_:)` files the Russian beside it.
enum TavernTalk {
    /// Whoever or whatever is talked to.
    struct Who {
        let id: String
        let portrait: String
        let name: String
        let greeting: String
        /// A thing: the narrator says everything, its picture is a close-up.
        var isThing = false
        /// The first words are about a quest.
        var isQuest = false
        let topics: () -> [CityTalk.Topic]
    }

    /// What the talk can do for the tavern (`CityTalk.Topic.deed`).
    enum Deed: String {
        case lock, fingers, room, chests, descent, mine, groth, mort, gretta, thorgul, vial, find
        /// The door with a face: take the quest, go under the tavern, go to the door.
        case takeDoor, cellar, door
        /// Grotmund's drinks.
        case bar
    }

    /// What the talk needs to know of the hero.
    struct Hero {
        var level: Int
        var hasChest: Bool
        /// The archfiend is dead: the thumb hangs on the hero's wall.
        var hasThumb: Bool
        /// Today's vial and find: true = to be had, false = taken (with the wait), nil = the server
        /// gives none.
        var vial: Bool? = nil
        var find: Bool? = nil
        var nextGift = ""
        /// The Thief has given the hero's glove back in the city.
        var hasGloveBack = false
        /// Where the quest of the door with a face stands; nil while unknown.
        var door: FaceDoorQuest.Stage? = nil
        /// The server knows of Grotmund's drinks.
        var hasBar = false
    }

    // MARK: Russian

    /// The Russian of every line said here, keyed by its English. Filled as the lines are made.
    static var russian: [String: String] = [:]

    /// A line in both languages: files the Russian, gives back the English (the key).
    @discardableResult
    static func t(_ english: String, _ russian: String) -> String {
        Self.russian[english] = russian
        return english
    }

    // MARK: The people

    static let hostIds = ["mort", "thief", "groth", "gretta", "thorgul", "osric"]

    /// One word over each head in the hall.
    static func tab(_ id: String) -> String {
        switch id {
        case "mort": t("Mort", "Морт")
        case "thief": t("The Thief", "Вор")
        case "groth": t("Grotmund", "Гротмунд")
        case "gretta": t("Gretta", "Гретта")
        case "thorgul": t("Thorgul", "Торгул")
        case "skeleton": t("Leaky", "Дырявый")
        case "orc": t("Sleepless", "Бессонный")
        case "wolf": t("Mangy", "Облезлый")
        case "smoker": t("The Smoker", "Курильщик")
        default: t("Sir Osric", "Сэр Осрик")
        }
    }

    /// What each of them mutters now and then, unasked. All of it has a voice (`city_lines.py`).
    static func remarks(_ id: String) -> [String] {
        switch id {
        case "mort": [t("Hear that? Knocking.", "Стучит. Слышишь?"), t("The city is dying. Business is up.", "Город умирает. У меня дела идут в гору."),
                      t("I moved closer. To take your measurements.", "Подвинулся поближе. Мерку снять.")]
        case "thief": [t("I took nothing. Yet.", "Я ничего не брал. Пока."), t("What falls belongs to nobody.", "Что упало, то ничьё.")]
        case "groth": [t("I am not topping you up.", "Доливать не буду."), t("I take bets. I do not make them.", "Ставки принимаю. Сам не ставлю."),
                       t("Dripping from the balcony again. I am adding it to the bill.", "Опять с балкона капает. В счёт запишу."),
                       t("The crown on the barrels is real. Clean water is only in the top one.", "Корона на бочках настоящая. Чистая вода только в верхней."),
                       t("Leaking? Then it's full.", "Течёт? Значит, полная.")]
        case "gretta": [t("The lantern is not for light. It helps me identify people.", "Фонарь не для света. Опознавать удобнее."),
                        t("How far have they heard of you? Not far.", "Думаешь, о тебе далеко слышали? Недалеко.")]
        case "thorgul": [t("Miss your quota and you don't go home. Not that you have one.", "Норму не сделал, домой не идёшь. Дома, правда, тоже нет."),
                         t("The cart is full again.", "Вагонетка опять полная.")]
        case "osric": [t("To those nobody pours for!", "За тех, кому уже не наливают!"),
                       t("Seen my leg? It ran out of its grave again.", "Ногу мою не видели? Опять из могилы сбежала.")]
        case "skeleton": [t("Third hour of drinking. It all goes right through me.", "Третий час пью. Всё мимо."),
                          t("I cannot die. Turns out I cannot get drunk either.", "Умереть мне нельзя. Напиться, выходит, тоже."),
                          t("They are swearing down there again. What did I do? I am just drinking.", "Снизу опять ругаются. А я при чём? Я пью.")]
        case "orc": [t("Orcs do not sleep. Orcs wait for a refill.", "Орки не спят. Орки ждут, когда нальют."),
                     t("That is not drool. I am giving it back.", "Это не слюни. Это я возвращаю."),
                     t("My hands wanted work. I gave them a mug.", "Руки просят работы. Дал им кружку."), toast]
        case "wolf": [t("They took our forest. They gave us a drink for it.", "Лес у нас забрали. Взамен налили."),
                      t("Say \"good boy\" one more time and I take the hand.", "Ещё раз скажешь «хороший мальчик», откушу руку."),
                      t("I am shedding. They say it is the water. They say it, and they drink it.", "Шерсть лезет. Говорят, от воды. Говорят и пьют.")]
        case "smoker": [t("Four days without a drink. On the fifth, everyone drinks.", "Четвёртый день не пью. На пятый пьют все."),
                        t("There is a lodger in the far room. His eyes are blue. I hold the door.", "В дальней комнате жилец. Глаза у него синие. Дверь держу я."),
                        t("Smoke is more honest. At least it gets out of this city.", "Дым честнее. Он хотя бы уходит из города.")]
        default: []
        }
    }

    /// The orc says it, and everyone lifts his mug.
    static let toast = t("To the ones nobody bet on!", "За тех, на кого не ставили!")

    /// What they say of a hero who has drunk clean water: he does not smell, and does not glow.
    static func aboutSober(_ id: String) -> String? {
        switch id {
        case "mort": t("He smells of nothing. Creepy. Even mine smell.", "Не пахнет ничем. Жуть. Даже мои пахнут.")
        case "gretta": t("Everyone is staring at you. You do not glow.", "На тебя смотрят все. Ты не светишься.")
        case "orc": t("He isn't blue. Is he from the castle?", "Он не синий. Он из замка?")
        default: nil
        }
    }

    /// The narrator, as the hero comes up to his room.
    static let yourRoom = t("Your room. The lock runs on trust. The Thief gave his word.", "Твоя комната. Замок держится на честном слове. Слово дал Вор.")

    static func host(_ id: String, hero: Hero) -> Who {
        switch id {
        case "mort": mort(hero)
        case "thief": thief(hero)
        case "groth": groth(hero)
        case "gretta": gretta(hero)
        case "thorgul": thorgul()
        default: osric()
        }
    }

    private static func mort(_ hero: Hero) -> Who {
        Who(id: "mort", portrait: "npc-city-digger",
            name: t("Mort the Gravedigger", "Морт, могильщик"),
            greeting: t("Forty years I have been digging. I bury deeper than most.", "Сорок лет копаю. Хороню глубже других.")) {
            [
                CityTalk.Topic(
                    id: "tavern.mort.lock",
                    question: t("What is that box?", "Что за ящик у тебя?"),
                    answers: [t("Dug it up by the old burial pit. A lock of four bones, three tries. Those who buried remember the order. I buried.",
                                "Выкопал у старого могильника. Замок из четырёх костей, три попытки. Порядок помнят те, кто хоронил. Я хоронил.")],
                    gives: TavernQuest.clueMort,
                    tale: [t("Head, legs, chest, head. That is how they were laid.", "Голова, ноги, грудь, голова. Так их клали."),
                           t("Sir Osric stood beside me. He will tell you otherwise. He tells everyone otherwise.",
                             "Сэр Осрик стоял рядом. Он скажет иначе. Он всем говорит иначе.")],
                    deed: Deed.lock.rawValue, deedTitle: t("Turn the bones", "Повернуть кости")),
                CityTalk.Topic(
                    id: "tavern.mort.helm",
                    question: t("Whose helmet is on the post?", "Чей шлем на перилах?"),
                    answers: [t("The town's. Hargrim fitted it for three. I buried three with it. And dug it up three times: property.",
                                "Городской. Харгрим правил его для троих. Я троих закопал вместе с ним. И трижды выкопал: имущество.")],
                    book: "helm-of-three-burials"),
                CityTalk.Topic(
                    id: "tavern.mort.leg",
                    question: t("What is knocking?", "Что у тебя стучит?"),
                    answers: [t("In the fresh grave. Sir Osric's leg. Bury it shallow, it is on top by morning. Deep, by spring.", "Нога сэра Осрика, в свежей могиле. Мелко зароешь, к утру вылезет. Глубоко, к весне.")]),
                CityTalk.Topic(
                    id: "tavern.mort.trade",
                    question: t("How is business?", "Как дела идут?"),
                    answers: [t("The city has been dying for forty years. I am the only one whose business is going up.",
                                "Город умирает сорок лет. У меня одного дела идут в гору.")],
                    book: "mort-the-gravedigger"),
            ]
        }
    }

    private static func thief(_ hero: Hero) -> Who {
        Who(id: "thief", portrait: "npc-city-thief",
            name: t("The Thief", "Вор"),
            greeting: hero.hasGloveBack
                ? CityTalk.thiefAfter
                : t("This bag? Not mine. That is, mine. The glove in it is yours, but I found it.", "Мешок? Не мой. То есть мой. Перчатка в нём твоя, но я её нашёл.")) {
            let rest: [CityTalk.Topic] = [
                CityTalk.Topic(
                    id: "tavern.thief.bag",
                    question: t("What is in the bag?", "Что в мешке?"),
                    answers: [t("Buttons, teeth and your glove. Found it. I swear on something of somebody else's.",
                                "Пуговицы, зубы и твоя перчатка. Нашёл. Клянусь чем-нибудь чужим.")]),
                CityTalk.Topic(
                    id: "tavern.thief.worth",
                    question: t("What is worth most here?", "Что здесь самое дорогое?"),
                    answers: [t("Water. A cup from the king's barrel costs what your helmet does. Head included.",
                                "Вода. Кружка из королевской бочки стоит как твой шлем. Вместе с головой.")]),
                CityTalk.Topic(
                    id: "tavern.thief.tale",
                    question: t("What is out past the wall?", "Что там, за стеной?"),
                    answers: [t("Five cities, to the west. Gates open. Tables laid.", "Пять городов, к западу. Ворота открыты. Столы накрыты.")],
                    tale: [t("Everybody is still sitting there. Dry. Light as wasp nests.", "Все до сих пор там сидят. Сухие. Лёгкие, как осиные гнёзда."),
                           t("The dragon did not burn them. He drank them. In one night.", "Дракон их не сжёг. Он их выпил. За одну ночь."),
                           t("I took a spoon from one. I put it back. I do not put things back.", "У одного я взял ложку. И вернул. А я ничего не возвращаю.")],
                    book: "the-dry-cities"),
            ]
            return findTopic(hero) + rest.filter { !hero.hasGloveBack || $0.id != "tavern.thief.bag" }
        }
    }

    private static func groth(_ hero: Hero) -> Who {
        Who(id: "groth", portrait: "npc-tavern",
            name: t("Grotmund", "Гротмунд"),
            greeting: hero.hasBar ? TavernDrink.greeting : t("I pour exactly. I count in my head.", "Наливаю ровно. Считаю в уме.")) {
            let pour = CityTalk.Topic(id: "tavern.groth.bar", question: t("Pour me one", "Налей мне"), answers: [], deed: Deed.bar.rawValue, isDeed: true)
            let room: CityTalk.Topic = hero.hasChest
                    ? CityTalk.Topic(
                        id: "tavern.groth.room",
                        question: t("Do you rent rooms?", "Сдаёшь комнаты?"),
                        answers: [t("Yours is upstairs, on the left. A bigger chest, a bigger room. I do not count what is in it.",
                                    "Твоя наверху, слева. Сундук больше, комната больше. Что в сундуке, я не считаю.")],
                        deed: Deed.room.rawValue, deedTitle: t("Go up to the room", "Подняться в комнату"))
                    : CityTalk.Topic(
                        id: "tavern.groth.room",
                        question: t("Do you rent rooms?", "Сдаёшь комнаты?"),
                        answers: [t("To those who have something to keep. Buy a chest and the key is yours. Upstairs, on the left.",
                                    "Тем, у кого есть что хранить. Купишь сундук, дам ключ. Наверх и налево.")],
                        deed: Deed.chests.rawValue, deedTitle: t("Choose a chest", "Выбрать сундук"))
            let rest: [CityTalk.Topic] = [
                CityTalk.Topic(
                    id: "tavern.served",
                    question: "Did you really serve the Remembering?",
                    answers: ["Forty Harvests I washed his fists. The water in the basin was red every time. Not his."]),
                CityTalk.Topic(
                    id: "tavern.tale",
                    question: "Tell me about that night.",
                    answers: ["On the forty-first, five walked out together. He laughed. He did not care how many."],
                    tale: ["He held out his palm for his bone. I put it in another. The one that was closer.",
                           "It took a long time. He screamed once. There has been no shore there since.",
                           "That is all. I am not topping you up."],
                    book: "the-night-of-the-short-hand"),
                CityTalk.Topic(
                    id: "tavern.groth.bone",
                    question: t("Did you pick the wrong palm on purpose?", "Ты ошибся ладонью нарочно?"),
                    answers: [t("I made a mistake. Forty Harvests I watched, counted and waited for the year five came out together. Then I made a mistake.",
                                "Ошибся. Сорок Жатв смотрел, считал и ждал, когда выйдут сразу пятеро. Дождался. И ошибся.")],
                    book: "who-stole-the-bone", level: 45),
            ]
            return (hero.hasBar ? [pour] : []) + vialTopic(hero) + [room] + rest
        }
    }

    /// Grotmund's vial for the day, when the server pours one.
    private static func vialTopic(_ hero: Hero) -> [CityTalk.Topic] {
        switch hero.vial {
        case true?:
            [CityTalk.Topic(id: "tavern.groth.vial", question: t("A vial for the day", "Налей склянку на сегодня"),
                            answers: [t("One. On the house. What is in it, ask Snirk.", "Одна. За счёт дома. Что в ней, знает Шнырк.")],
                            deed: Deed.vial.rawValue, isDeed: true)]
        case false?:
            [CityTalk.Topic(id: "tavern.groth.vial-wait",
                            question: t("Next vial in \(hero.nextGift)", "Склянка будет через \(hero.nextGift)"),
                            answers: [t("You drank yours today. Tomorrow I pour again.", "Своё ты сегодня выпил. Завтра налью.")])]
        case nil:
            []
        }
    }

    /// What the Thief "found" of yours today, when the server lets him.
    private static func findTopic(_ hero: Hero) -> [CityTalk.Topic] {
        switch hero.find {
        case true?:
            [CityTalk.Topic(id: "tavern.thief.find", question: t("Found anything of mine?", "Ничего моего не находил?"),
                            answers: [t("I did. Purely by chance. Take it before I change my mind.", "Нашёл. Совершенно случайно. Держи, пока я не передумал.")],
                            deed: Deed.find.rawValue, isDeed: true)]
        case false?:
            [CityTalk.Topic(id: "tavern.thief.find-wait",
                            question: t("Look again in \(hero.nextGift)", "Поищи ещё через \(hero.nextGift)"),
                            answers: [t("Nothing today. I will look tomorrow. On you.", "Сегодня ничего. Завтра поищу. У тебя.")])]
        case nil:
            []
        }
    }

    private static func gretta(_ hero: Hero) -> Who {
        let quest = FaceDoorTalk.topics(at: hero.door)
        return Who(id: "gretta", portrait: "npc-dungeon",
            name: t("Gretta", "Гретта"),
            greeting: FaceDoorTalk.greeting(at: hero.door, level: hero.level)
                ?? t("I am not unkind and not kind. I am tired. Speak.", "Я не злая и не добрая. Я усталая. Говори."),
            isQuest: !quest.isEmpty) {
            // While the way down is shut she has one errand: the quest. Four questions at most.
            let errands: [CityTalk.Topic] = [
                CityTalk.Topic(
                    id: "tavern.gretta.errands",
                    question: t("Any errands?", "Есть поручение?"),
                    answers: [t("There is always something down there. Go down, and come back with what you find.",
                                "Внизу всегда что-то есть. Спускайся и возвращайся с тем, что найдёшь.")],
                    deed: Deed.descent.rawValue, deedTitle: t("Down into the Descent", "Отправиться в Спуск")),
                CityTalk.Topic(
                    id: "tavern.gretta.known",
                    question: t("How far do they know me?", "Далеко обо мне знают?"),
                    answers: [t("They know you as far as the catacombs. Past that you are just meat with a smell.",
                                "Тебя знают до катакомб. Дальше ты просто мясо с запахом.")]),
            ]
            let rest: [CityTalk.Topic] = [
                CityTalk.Topic(
                    id: "tavern.gretta.here",
                    question: t("Why are you not at the gates?", "Почему ты не у ворот?"),
                    answers: [t("The gates are not locked. There is no need. The beer is here.", "Ворота не заперты. Незачем. А пиво здесь.")]),
                CityTalk.Topic(
                    id: "tavern.gretta.tale",
                    question: t("Has anyone ever left for good?", "Уходил кто-нибудь насовсем?"),
                    answers: [t("They have.", "Уходили.")],
                    tale: [t("The dragon followed them.", "Дракон шёл за ними."), t("And then came back here. Angry.", "А потом возвращался сюда. Злой.")],
                    book: "gretta-the-gate-guard"),
            ]
            return (quest.isEmpty ? errands : quest) + rest
        }
    }

    private static func thorgul() -> Who {
        Who(id: "thorgul", portrait: "npc-mine",
            name: t("Thorgul", "Торгул"),
            greeting: "Quota first. Talk after.") {
            [
                CityTalk.Topic(
                    id: "tavern.thorgul.hands",
                    question: t("Need hands?", "Нужны руки?"),
                    answers: [t("I do. Between fights. The cart does not wait.", "Нужны. Между боями. Вагонетка не ждёт.")],
                    deed: Deed.mine.rawValue, deedTitle: t("To the mine", "В шахту")),
                CityTalk.Topic(id: "mine.cart", question: "Who loads the cart?", answers: ["I do not ask. It is full. That is enough."]),
                CityTalk.Topic(id: "mine.shift", question: "What happened to the night shift?",
                               answers: ["Locked themselves in. Politely, with a note. Still making quota."]),
                CityTalk.Topic(
                    id: "mine.tale",
                    question: "What were you digging for?",
                    answers: ["Water. Water with no blue in it."],
                    tale: ["Nine years down. In the tenth the lower shift broke into something that was there before us.",
                           "The foreman stepped into the melt to plug it. He did not plug it. He is still down there, counting heads.",
                           "We found fire. And gold. The king likes gold: it buys his water."],
                    book: "gold-mine"),
            ]
        }
    }

    private static func osric() -> Who {
        Who(id: "osric", portrait: "npc-city-knight",
            name: "Sir Osric the Legless",
            greeting: t("I refused to bleed for a year. It cost me a leg.", "Я целый год отказывался проливать кровь. Это стоило мне ноги.")) {
            [
                CityTalk.Topic(
                    id: "tavern.osric.lock",
                    question: t("Remember the order of the bones?", "Помнишь порядок костей?"),
                    answers: [t("Of course. Head, chest, legs, head. I stood right there. Nearly sober.",
                                "Конечно. Голова, грудь, ноги, голова. Я стоял рядом. Почти трезвый.")],
                    gives: TavernQuest.clueOsric,
                    tale: [t("The bell? Let it ring. It lights that name for everyone.", "Колокол? Пусть звонит. Он это имя всем показывает.")],
                    book: "buried-bell"),
                CityTalk.Topic(
                    id: "tavern.osric.toast",
                    question: t("What are you drinking to?", "За что пьёшь?"),
                    answers: [t("To the ones on ice. Nobody pours for them.", "За тех, кто во льду. Им не наливают.")]),
                CityTalk.Topic(
                    id: "tavern.osric.leg",
                    question: t("How did you lose the leg?", "Как ты потерял ногу?"),
                    answers: [t("I did not fight for a year. So it fought for me. At night. With me.", "Я год не дрался. Нога дралась за меня. По ночам. Со мной.")]),
                CityTalk.Topic(
                    id: "tavern.osric.tale",
                    question: t("What happens if you just refuse?", "А если просто отказаться?"),
                    answers: [t("I refused. A whole year. I thought it would fade.", "Я отказался. На целый год. Думал, синяя кровь сама рассосётся.")],
                    tale: [t("It does not fade. It gathers. In me it gathered in the leg.", "Не рассасывается. Копится. У меня вся собралась в ноге."),
                           t("The leg went blue. Then it started making its own decisions.", "Нога посинела. Потом начала сама принимать решения."),
                           t("The king keeps the others who refused on ice. I was lucky. I only lost a leg.",
                             "Остальных, кто отказался, король держит во льду. Мне повезло. Я потерял только ногу.")],
                    book: "sir-osric-the-legless"),
            ]
        }
    }

    // MARK: The things

    /// A page of the Book told by the narrator: its lead (or first paragraph), the rest as a tale.
    private static func page(_ id: String, _ english: String = tr("Look closer", "Приглядись"), _ russian: String = "Рассмотреть ближе",
                             fromLead: Bool = true, level: Int? = nil) -> CityTalk.Topic {
        let question = t(english, russian)
        guard let page = TavernLore.pages[id] else {
            return CityTalk.Topic(id: "page.\(id)", question: question, answers: ["…"], book: id, level: level)
        }
        let first = fromLead ? page.lead : (page.text.first ?? page.lead)
        let rest = fromLead ? page.text : Array(page.text.dropFirst())
        return CityTalk.Topic(id: "page.\(id)", question: question, answers: [first], tale: Array(rest.prefix(3)), book: id, level: level)
    }

    private static func title(_ id: String) -> String { TavernLore.pages[id]?.title ?? id }
    private static func lead(_ id: String) -> String { TavernLore.pages[id]?.lead ?? "" }

    static func thing(_ id: String, hero: Hero) -> Who? {
        switch id {
        case "box":
            return Who(id: id, portrait: "tavern-thing-box", name: title("the-bone-lock"),
                       greeting: t("A box from the old burial pit. Mort dug it up and cannot open it.", "Ящик из старого могильника. Морт его выкопал, открыть не может."),
                       isThing: true) {
                [CityTalk.Topic(id: "tavern.box.turn", question: t("Turn the bones", "Повернуть кости"), answers: [],
                                deed: Deed.lock.rawValue, isDeed: true),
                 page("the-bone-lock", "What lock is this?", "Что за замок?")]
            }
        case "helm":
            return Who(id: id, portrait: "tavern-thing-helm", name: title("helm-of-three-burials"), greeting: lead("helm-of-three-burials"), isThing: true) {
                [CityTalk.Topic(id: "tavern.helm.mort", question: t("Ask Mort", "Спросить Морта"), answers: [], deed: Deed.mort.rawValue, isDeed: true),
                 page("helm-of-three-burials", "Whose is it?", "Чей он?")]
            }
        case "portrait":
            return Who(id: id, portrait: "tavern-thing-portrait", name: title("king-rothgar"),
                       greeting: t("The portrait was hung by decree. Grotmund wipes the frame. He does not touch the face.",
                                   "Портрет повесили по указу. Гротмунд протирает раму. Лицо не трогает."), isThing: true) {
                [page("king-rothgar", "Who is he?", "Кто он?"),
                 page("rothgars-castle", "Why is he holding water?", "Почему у него вода?", fromLead: false),
                 page("what-the-king-fears", "What does he fear?", "Чего он боится?", level: 45)]
            }
        case "tapestry":
            return Who(id: id, portrait: "tavern-thing-tapestry", name: title("the-age-of-the-fist"), greeting: lead("the-age-of-the-fist"), isThing: true) {
                [page("the-age-of-the-fist", "What does it show?", "Что на нём?"),
                 page("he-who-remembers", "Who is the hooded one?", "Кто в капюшоне?"),
                 page("the-five-defeats", "What did he take?", "Что он забрал?")]
            }
        case "handmap":
            return Who(id: id, portrait: "tavern-thing-handmap", name: t("The chalk hand", "Рука мелом"),
                       greeting: t("Someone drew a hand in chalk. Five fingers, five crosses. Grotmund does not wipe it: people bet on it.",
                                   "Кто-то нарисовал мелом руку. Пять пальцев, пять крестов. Гротмунд не стирает: на неё ставят."), isThing: true) {
                [page("the-right-hand", "What are the crosses?", "Что за кресты?"),
                 TavernQuest.isOpen
                    ? CityTalk.Topic(id: "tavern.hand.open", question: t("The receipt: where the fingers are", "Расписка: где пальцы"), answers: [],
                                     deed: Deed.fingers.rawValue, isDeed: true)
                    : CityTalk.Topic(id: "tavern.hand.where", question: t("Where can I learn more?", "Где узнать больше?"),
                                     answers: [t("Snirk and Rix sell receipts. One, they say, lies in Mort's box. Under a bone lock.",
                                                 "Расписки продают Шнырк и Рикс. Одна, говорят, лежит в ящике у Морта, под костяным замком.")])]
            }
        case "mug":
            return Who(id: id, portrait: "tavern-thing-mug", name: title("the-sixth-mug"), greeting: lead("the-sixth-mug"), isThing: true) {
                [page("the-sixth-mug", fromLead: false)]
            }
        case "ledger":
            let line = t("Line \(hero.level). Name, bets for, bets against. The column \"how it ended\" is still empty.",
                         "Строка \(hero.level). Имя, ставки за, ставки против. Графа «чем кончилось» пока пустая.")
            return Who(id: id, portrait: "tavern-thing-ledger", name: title("grotmunds-ledger"), greeting: lead("grotmunds-ledger"), isThing: true) {
                [CityTalk.Topic(id: "tavern.ledger.line", question: t("Find your line", "Найти свою строку"), answers: [line], book: "the-dark-horse"),
                 page("grotmunds-ledger", fromLead: false),
                 page("the-cutters-knife", "The knife in the book", "Нож в книге", level: 20)]
            }
        case "basin":
            return Who(id: id, portrait: "tavern-thing-basin", name: t("The copper basin", "Медный таз"),
                       greeting: t("Forty Harvests the Remembering's fists were washed in it. The water was red every time. Not his.",
                                   "Сорок Жатв в нём мыли кулаки Помнящего. Вода каждый раз была красная. Не его."), isThing: true) {
                [page("grotmund", "Who washed them?", "Кто их мыл?")]
            }
        case "barrels":
            return Who(id: id, portrait: "tavern-thing-barrels", name: t("Barrels with the crown", "Бочки с короной"),
                       greeting: t("Water hauled in from beyond the pass, bought with the mine's gold.", "Привозная вода из-за перевала. Её покупают на золото из шахты."),
                       isThing: true) {
                [page("the-wells", "Why not from a well?", "Почему не из колодца?"),
                 page("king-rothgar", "Whose crown?", "Чья корона?")]
            }
        case "vials":
            return Who(id: id, portrait: "tavern-thing-vials", name: t("The vials", "Склянки"),
                       greeting: t("Red in the vials. Grotmund keeps them behind the bar.", "В склянках кровь. Гротмунд держит их за стойкой."), isThing: true) {
                [CityTalk.Topic(id: "tavern.vials.groth", question: t("Ask Grotmund", "Спросить Гротмунда"), answers: [], deed: Deed.groth.rawValue, isDeed: true),
                 page("shop", "What is in them?", "Что в них?")]
            }
        case "slab":
            return Who(id: id, portrait: "tavern-thing-slab", name: title("fortunes-table"), greeting: lead("fortunes-table"), isThing: true) {
                [page("fortunes-table", fromLead: false), page("standing-stones", "Where is it from?", "Откуда она?"),
                 CityTalk.Topic(id: "tavern.slab.mugs", question: t("Whose mugs are these?", "Чьи это кружки?"),
                                answers: [t("The mugs stay here while Gretta works out whose face this was.",
                                            "Кружки стоят, пока Гретта разбирает, чьё это было лицо.")])]
            }
        case "shards":
            return Who(id: id, portrait: "tavern-thing-shards", name: t("Belongings of the unidentified", "Вещи неопознанных"),
                       greeting: t("The belongings of the unidentified Gretta takes to Snirk. It is not theft, it is procedure.",
                                   "Вещи неопознанных Гретта относит Шнырку. Это не воровство, это порядок."), isThing: true) {
                [CityTalk.Topic(id: "tavern.shards.gretta", question: t("Ask Gretta", "Спросить Гретту"), answers: [], deed: Deed.gretta.rawValue, isDeed: true),
                 page("gretta-the-gate-guard", "Who is she?", "Кто она?")]
            }
        case "gold":
            return Who(id: id, portrait: "tavern-thing-gold", name: title("gold-mine"), greeting: lead("gold-mine"), isThing: true) {
                [CityTalk.Topic(id: "tavern.gold.thorgul", question: t("Ask Thorgul", "Спросить Торгула"), answers: [], deed: Deed.thorgul.rawValue, isDeed: true),
                 page("gold-mine", fromLead: false)]
            }
        case "tavern":
            return Who(id: id, portrait: "tavern-thing-slab", name: title("tavern"), greeting: lead("tavern"), isThing: true) {
                [page("tavern", "About the tavern", "Про таверну")]
            }
        default:
            return nil
        }
    }

    // MARK: The room

    /// The mannequin, dressed in the set of the hero's level.
    static func mannequin(_ set: TavernSet) -> Who {
        if let name = set.name, let line = set.line {
            return Who(id: "mannequin", portrait: set.portrait, name: name, greeting: line, isThing: true) {
                [page(set.book, "Where it comes from", "Откуда это")]
            }
        }
        return Who(id: "mannequin", portrait: set.portrait, name: title(set.book), greeting: lead(set.book), isThing: true) {
            [page(set.book, "What it gives", "Что он даёт", fromLead: false)]
        }
    }

    /// The third witness of the bone lock is a dream in the hero's own bed.
    static func dream(tier: Int) -> Who {
        Who(id: "dream", portrait: "tavern-bed-\(tier)", name: t("A dream", "Сон"),
            greeting: t("You dream of a pit and four bones. Someone lays them one by one: head, legs, chest, head. You wake with earth on your teeth.",
                        "Тебе снится яма и четыре кости. Кто-то кладёт их по одной: голова, ноги, грудь, голова. Ты просыпаешься с землёй на зубах."),
            isThing: true) {
            [CityTalk.Topic(id: "tavern.dream.lock", question: t("To the bone lock", "К костяному замку"), answers: [], deed: Deed.lock.rawValue, isDeed: true)]
        }
    }

    /// A keeper's trophy on the wall, or the hook still waiting for it.
    static func trophy(_ keeper: TavernKeeper, isSlain: Bool) -> Who {
        guard isSlain else {
            let line = t("The hook is empty. \(title(keeper.id)) is still waiting for you.", "Крюк пустой. \(title(keeper.id)) ещё ждёт тебя.")
            return Who(id: "hook", portrait: "tavern-trophy-board", name: t("An empty hook", "Пустой крюк"), greeting: line, isThing: true) { [] }
        }
        return Who(id: keeper.id, portrait: keeper.trophyArt, name: keeper.trophy, greeting: keeper.line, isThing: true) {
            [page(keeper.id, "Who it was", "Кто это был")]
        }
    }
}
