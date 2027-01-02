import SwiftUI

// MARK: - Who lives beyond the wall, and what lies about there

/// Words in both languages of the game.
struct FolkWords: Equatable {
    let en: String
    let ru: String

    init(_ en: String, _ ru: String) {
        self.en = en
        self.ru = ru
    }

    func callAsFunction(_ language: GameLanguage) -> String { language(en, ru) }
}

/// One kind of walker, or one kind of thing that opens (2026-12-28, Art: "scattered over the
/// open world, some mobs walking as in the hub… a snag, you poke it, it opens and a coin
/// drops… all of it tied to the lore"). Points are world units, `x, y, x, y…`; the numbers
/// are the approved prototype's.
///
/// What a thing holds is never said here: `/api/world/finds` deals and pays it.
struct WorldFolkKind: Identifiable, Equatable {
    let id: String
    let name: FolkWords
    /// Where a walker lives, for the journal before he is met. nil for a find.
    var land: FolkWords?
    /// From head to foot, world units.
    let size: Double
    var count = 1
    /// World units a second.
    var speed: Double = 0
    let sound: SFX
    /// A walker's road, or every place a find can turn up at.
    let points: [Double]
    /// The second of two walks a road of his own.
    var otherPoints: [Double] = []
    let lines: [FolkWords]
    /// His page in the Book.
    let book: String

    static func == (a: WorldFolkKind, b: WorldFolkKind) -> Bool { a.id == b.id }

    var isFind: Bool { land == nil }
    var portrait: String { "folk-" + id }

    static func road(_ points: [Double]) -> [CGPoint] {
        stride(from: 0, to: points.count - 1, by: 2).map { CGPoint(x: points[$0], y: points[$0 + 1]) }
    }

    static func named(_ id: String) -> WorldFolkKind? { all.first { $0.id == id } }

    static let all: [WorldFolkKind] = walkers + finds

    // MARK: Walkers

    static let walkers: [WorldFolkKind] = [dog, leg, dead, stump, miner, pilgrim, beetle, thawed, crab, shadow, cart, shaving, deep, crow]

    static let dog = WorldFolkKind(
        id: "dog", name: FolkWords("The Dogs by the Wall", "Псы у стены"),
        land: FolkWords("By the gate", "У ворот"),
        size: 31, count: 5, speed: 62, sound: .creatureGrowl,
        points: [790, 325, 868, 402, 945, 415, 985, 470, 960, 560, 905, 515, 925, 440, 845, 335],
        lines: [
            FolkWords("They drink from the ditch under the arena. So they are blue. So they do not die.",
                      "Пьют из рва под ареной. Поэтому синие. Поэтому не дохнут."),
            FolkWords("They leave people alone. They wait for people to do it themselves.",
                      "Людей не трогают. Ждут, пока люди сами друг друга."),
            FolkWords("They follow the king's barrel all the way to the pass. Once a week it leaks.",
                      "За королевской бочкой идут до самого перевала. Раз в неделю она подтекает."),
        ],
        book: "the-blood-in-the-wells"
    )

    static let leg = WorldFolkKind(
        id: "leg", name: FolkWords("Sir Osric's Leg", "Нога сэра Осрика"),
        land: FolkWords("The road to the camp", "Дорога к лагерю"),
        size: 35, count: 1, speed: 34, sound: .armorClink,
        points: [455, 398, 520, 388, 585, 382, 640, 372, 590, 418, 520, 412],
        lines: [
            FolkWords("Buried. Dug itself out. Does not write to its owner.",
                      "Похоронена. Выкопалась. Хозяину не пишет."),
            FolkWords("Osric would not walk onto the sand for a year. Now it walks out for both of them.",
                      "Осрик год не выходил на песок. Она теперь выходит за двоих."),
            FolkWords("It kicked you. That means it likes you.",
                      "Пнула. Значит, признала."),
        ],
        book: "sir-osric-the-legless"
    )

    static let dead = WorldFolkKind(
        id: "dead", name: FolkWords("A Tenant With No Room", "Жилец без места"),
        land: FolkWords("The Drowned Yard", "Затопленный погост"),
        size: 59, count: 1, speed: 11, sound: .boneCrunch,
        points: [1015, 570, 1036, 618, 1104, 628, 1116, 584, 1184, 594, 1200, 634, 1128, 632, 1060, 580],
        lines: [
            FolkWords("His grave flooded. He is looking for a drier one. He brings the slab: the bill is on it.",
                      "Могилу залило. Ищет, где посуше. Плиту носит с собой: на ней счёт."),
            FolkWords("At every hole he asks politely: “Is this one taken?”",
                      "Про каждую яму вежливо спрашивает: «Здесь занято?»"),
            FolkWords("He lay down twice. Both times he was on top again by morning. He took it personally.",
                      "Ложился дважды. К утру оба раза оказывался сверху. Обиделся."),
        ],
        book: "the-drowned-yard"
    )

    static let stump = WorldFolkKind(
        id: "stump", name: FolkWords("The Snag", "Коряга"),
        land: FolkWords("The dead forest", "Мёртвый лес"),
        size: 44, count: 2, speed: 9, sound: .woodSplinter,
        points: [322, 958, 334, 996, 384, 990, 402, 950, 362, 944],
        otherPoints: [150, 560, 190, 545, 218, 562, 172, 578],
        lines: [
            FolkWords("The beastfolk lost this forest, but it never stopped listening. This one watches, too.",
                      "Лес зверолюды проиграли, но слушать он не перестал. Эта ещё и смотрит."),
            FolkWords("It does not chew the coin. It holds it until somebody puts a hand in.",
                      "Монету не жуёт. Держит, пока кто-нибудь не сунет руку."),
            FolkWords("It has followed you since the pines. It pretends it has always been lying here.",
                      "Шла за тобой от самых сосен. Делает вид, что всегда тут лежала."),
        ],
        book: "root-burrow"
    )

    static let miner = WorldFolkKind(
        id: "miner", name: FolkWords("The Night Shift", "Ночная смена"),
        land: FolkWords("The rails by the mine", "Рельсы у шахты"),
        size: 52, count: 3, speed: 13, sound: .chainRattle,
        points: [1012, 852, 1062, 862, 1108, 876, 1150, 896, 1205, 922, 1150, 950, 1112, 975],
        lines: [
            FolkWords("The shift is not over. So they were told. Then there was nobody left to tell them.",
                      "Смена не кончена. Им так сказали. Потом говорить стало некому."),
            FolkWords("You have been counted. It did not add up. You have been counted again.",
                      "Тебя пересчитали. Не сошлось. Пересчитали ещё раз."),
            FolkWords("The lantern went out twenty years ago. Nobody noticed.",
                      "Фонарь не горит лет двадцать. Никто не заметил."),
        ],
        book: "the-old-gallery"
    )

    static let pilgrim = WorldFolkKind(
        id: "pilgrim", name: FolkWords("Pilgrims", "Паломники"),
        land: FolkWords("The road to the sword", "Дорога к мечу"),
        size: 49, count: 3, speed: 12, sound: .clothRustle,
        points: [708, 288, 730, 344, 782, 392, 850, 406, 908, 362],
        lines: [
            FolkWords("They are going to bow to the sword of the Remembering. He never had a sword. There is nobody to tell them.",
                      "Идут кланяться мечу Помнящего. Меча у него никогда не было. Сказать им некому."),
            FolkWords("They bow to the sword. They bow to the barrel. They bow to you, to be safe.",
                      "Кланяются мечу. Кланяются бочке. Тебе тоже, на всякий случай."),
            FolkWords("All three are missing a little finger. You do not ask a pilgrim about that.",
                      "У всех троих нет мизинца. Паломников про это не спрашивают."),
        ],
        book: "the-giants-sword"
    )

    static let beetle = WorldFolkKind(
        id: "beetle", name: FolkWords("The Counting Beetle", "Счётный жук"),
        land: FolkWords("The land of the Reckoners", "Земля Счетоводов"),
        size: 27, count: 3, speed: 15, sound: .shellShuffle,
        points: [185, 1835, 262, 1862, 345, 1842, 408, 1812, 350, 1880, 255, 1885],
        lines: [
            FolkWords("The Reckoners left. The beetle goes on counting. Right now it is counting you.",
                      "Счетоводы ушли. Жук считает дальше. Сейчас он считает тебя."),
            FolkWords("It wrote you down. It thought. It crossed you out.",
                      "Записал. Подумал. Зачеркнул."),
            FolkWords("There is a coin in its belly. The ledger says there is not.",
                      "В брюхе монета. По ведомости её нет."),
        ],
        book: "the-reckoners"
    )

    static let thawed = WorldFolkKind(
        id: "thawed", name: FolkWords("The Thawed One", "Оттаявший"),
        land: FolkWords("The tongue of the glacier", "Язык ледника"),
        size: 54, count: 1, speed: 6, sound: .frostCrackle,
        points: [838, 772, 852, 802, 836, 838, 858, 868, 848, 820],
        lines: [
            FolkWords("He refused to fight. The king did not like that. The ice did.",
                      "Отказался драться. Короля это не устроило. Лёд устроило."),
            FolkWords("He has walked eleven steps. This winter's record.",
                      "Прошёл одиннадцать шагов. Рекорд этой зимы."),
            FolkWords("Touch him and he freezes back. It is quieter in there.",
                      "Тронешь, и он замёрзнет обратно. Там спокойнее."),
        ],
        book: "glacier-edge"
    )

    static let crab = WorldFolkKind(
        id: "crab", name: FolkWords("The Lodger", "Квартирант"),
        land: FolkWords("The shoal", "Отмель"),
        size: 26, count: 2, speed: 20, sound: .teethClatter,
        points: [878, 1722, 886, 1760, 934, 1752, 944, 1714, 992, 1712, 1002, 1744, 950, 1734, 905, 1730],
        lines: [
            FolkWords("A skull off Edric's ship. The gold tooth is his, the lodger is new.",
                      "Череп с корабля Эдрика. Зуб золотой, жилец новый."),
            FolkWords("Knock. It will pretend nobody is home.",
                      "Постучи. Он сделает вид, что никого нет."),
            FolkWords("The last lodger did not mind the tide either.",
                      "Прошлый жилец тоже считал, что прилив ему не помеха."),
        ],
        book: "the-shallows"
    )

    static let shadow = WorldFolkKind(
        id: "shadow", name: FolkWords("Your Outline", "Твой контур"),
        land: FolkWords("The edge of the Shadow Realm", "Край Царства теней"),
        size: 74, count: 1, speed: 10, sound: .magicShimmer,
        points: [1092, 1212, 1140, 1238, 1182, 1252, 1150, 1290, 1105, 1262],
        lines: [
            FolkWords("It is going where you are going. A little sooner.",
                      "Идёт туда же, куда ты. Чуть раньше."),
            FolkWords("It did what you did. Then it did something you have not done yet.",
                      "Повторил за тобой. Потом сделал то, чего ты ещё не делал."),
            FolkWords("It will strike where you strike. So think about where.",
                      "Ударит туда же, куда и ты. Так что подумай куда."),
        ],
        book: "your-outline"
    )

    static let cart = WorldFolkKind(
        id: "cart", name: FolkWords("The King's Barrel", "Королевская бочка"),
        land: FolkWords("The road to the pass", "Дорога на перевал"),
        size: 79, count: 1, speed: 15, sound: .doorCreak,
        points: [748, 268, 780, 346, 842, 412, 888, 478, 900, 545, 886, 610, 868, 672, 820, 762, 748, 836],
        lines: [
            FolkWords("Water from beyond the pass. No blue in it. A mug costs as much as your helmet, head included.",
                      "Вода из-за перевала. Чистая, без синей крови. Кружка стоит как твой шлем, вместе с головой."),
            FolkWords("“Step away from the barrel. You glow.”",
                      "«Отойди от бочки. Ты светишься»."),
            FolkWords("The boot on the axle belonged to somebody who asked for a sip.",
                      "Ботинок на оси остался от того, кто попросил глоток."),
        ],
        book: "rothgars-castle"
    )

    static let shaving = WorldFolkKind(
        id: "shaving", name: FolkWords("Shavings", "Стружка"),
        land: FolkWords("The yard of the forge", "Двор кузни"),
        size: 19, count: 6, speed: 46, sound: .debrisSettle,
        points: [705, 1338, 742, 1376, 800, 1382, 828, 1342, 890, 1350, 905, 1382, 850, 1384, 776, 1346],
        lines: [
            FolkWords("The carver has been cutting one bone for forty years. Nobody was hired to sweep up.",
                      "Резчик сорок лет режет одну кость. Подметать за ним никого не наняли."),
            FolkWords("They fell apart. They will pull themselves together. There is always one piece left over.",
                      "Развалились. Сейчас соберутся. Одна деталь всегда лишняя."),
            FolkWords("They run in circles. The bone still remembers it was a hand.",
                      "Бегают кругами. Кость ещё помнит, что была рукой."),
        ],
        book: "volcanic-forge"
    )

    static let deep = WorldFolkKind(
        id: "deep", name: FolkWords("Not a Rock", "Не скала"),
        land: FolkWords("The lower sea", "Нижнее море"),
        size: 84, count: 1, speed: 0, sound: .rockCrumble,
        points: [935, 1880, 415, 1345, 1445, 1985],
        lines: [
            FolkWords("Sailors steered by it. Then it opened its eyes.",
                      "Моряки сверяли по ней курс. Потом она открыла глаза."),
            FolkWords("Rocks do not blink. You are asked not to call this one a rock.",
                      "Скалы не моргают. Эту просят не называть скалой."),
            FolkWords("Ulghara knows what it is. Ulghara is not telling.",
                      "Что она такое, знает Ульгара. Ульгара молчит."),
        ],
        book: "the-lone-rock"
    )

    static let crow = WorldFolkKind(
        id: "crow", name: FolkWords("Crows", "Вороны"),
        land: FolkWords("Over the Colossus", "Над Колоссом"),
        size: 30, count: 6, speed: 58, sound: .swingWhoosh,
        points: [720, 440, 860, 470, 975, 610, 1020, 700, 900, 720, 800, 560],
        lines: [
            FolkWords("They circle over whoever will lie down soon. They have circled over the Colossus for a long time.",
                      "Кружат над тем, кто скоро ляжет. Над Колоссом кружат давно."),
            FolkWords("They do not eat coins. They take them to somebody who counts.",
                      "Монеты не едят. Носят тому, кто их пересчитает."),
            FolkWords("One dropped something. The others acted as if they had never met.",
                      "Одна обронила. Остальные сделали вид, что не с ней."),
        ],
        book: "the-fallen-colossus"
    )

    // MARK: Things that open

    static let finds: [WorldFolkKind] = [hand, husk, bag, jar, nest, ice, slag, box, ears, clam]

    static let hand = WorldFolkKind(
        id: "hand", name: FolkWords("Buried Shallow", "Мелко зарыт"),
        size: 30, sound: .boneCrunch,
        points: [978, 432, 1110, 640, 620, 1408],
        lines: [
            FolkWords("They dug him in shallow. He will not lie still, but he gives honest change.",
                      "Зарыли мелко. Лежать не хочет, но сдачу отдаёт честно."),
            FolkWords("The fist held on for forty years. It let go for you. Do not flatter yourself.",
                      "Кулак держал сорок лет. Тебе разжал. Не обольщайся."),
            FolkWords("Mort did say: bury it shallow and it is on top by morning.",
                      "Морт говорил: мелко зароешь, к утру сверху."),
        ],
        book: "mort-the-gravedigger"
    )

    static let husk = WorldFolkKind(
        id: "husk", name: FolkWords("He Made It From the Dry City", "Дошёл из Сухого города"),
        size: 39, sound: .debrisSettle,
        points: [55, 1432, 345, 1418, 120, 1545],
        lines: [
            FolkWords("He made it. Most of him.",
                      "Дошёл. Почти весь."),
            FolkWords("You touched him and he crumbled. Coins do not crumble.",
                      "Тронул, и он осыпался. Монеты не осыпаются."),
            FolkWords("Light as a wasps' nest. The wasps, by the way, are alive.",
                      "Лёгкий, как осиное гнездо. Осы, к слову, живы."),
        ],
        book: "the-dry-cities"
    )

    static let bag = WorldFolkKind(
        id: "bag", name: FolkWords("What the Dead Left", "Вещи невернувшегося"),
        size: 34, sound: .clothRustle,
        points: [1010, 648, 1130, 1335, 905, 1668],
        lines: [
            FolkWords("Gretta has not been here yet. You are first. It is not theft. It is order.",
                      "Гретта сюда ещё не дошла. Ты первый. Это не воровство. Это порядок."),
            FolkWords("Bread, a boot, a purse. The other boot left with its owner.",
                      "Хлеб, сапог, кошель. Второй сапог ушёл с хозяином."),
            FolkWords("He meant to be back for supper. Supper is still here.",
                      "Собирался вернуться к ужину. Ужин ещё тут."),
        ],
        book: "gretta-the-gate-guard"
    )

    static let jar = WorldFolkKind(
        id: "jar", name: FolkWords("A Jar of Little Fingers", "Кувшин мизинцев"),
        size: 31, sound: .shellShuffle,
        points: [438, 330, 610, 352],
        lines: [
            FolkWords("The Cutters bring one little finger a year. Somebody forgot to take his ring off.",
                      "Обрезчики носят сюда по мизинцу в год. Кольцо кто-то снять забыл."),
            FolkWords("Full. It was a good year.",
                      "Полный. Хороший был год."),
            FolkWords("The fingers are not yours. The ring is now.",
                      "Пальцы не твои. Кольцо теперь твоё."),
        ],
        book: "the-cutters-knife"
    )

    static let nest = WorldFolkKind(
        id: "nest", name: FolkWords("The Nest", "Гнездо"),
        size: 37, sound: .swingWhoosh,
        points: [176, 372, 1015, 352, 1405, 1640],
        lines: [
            FolkWords("The crow has gone to complain. A stone, a tooth and a key. The key is not yours. Not yet.",
                      "Ворона улетела жаловаться. Камень, зуб и ключ. Ключ не твой. Пока."),
            FolkWords("She saved up for this all her life. It took you one touch.",
                      "Она копила это всю жизнь. Ты справился за одно касание."),
            FolkWords("Leave the tooth. It is dear to somebody.",
                      "Зуб оставь. Он кому-то дорог."),
        ],
        book: "standing-stones"
    )

    static let ice = WorldFolkKind(
        id: "ice", name: FolkWords("He Asked for One Thing", "Просил разжать"),
        size: 32, sound: .frostCrackle,
        points: [812, 690, 690, 962, 455, 925],
        lines: [
            FolkWords("He asked for one thing: to open his fist. It is open.",
                      "Просил об одном: разжать ему кулак. Разжали."),
            FolkWords("The hand is blue, the stone is violet, and Iskarn has it all written down.",
                      "Рука синяя, камень фиолетовый. У Искарна всё записано."),
            FolkWords("In spring there will be one more face here.",
                      "Весной здесь станет на одно лицо больше."),
        ],
        book: "frozen-abyss"
    )

    static let slag = WorldFolkKind(
        id: "slag", name: FolkWords("A Reject", "Брак"),
        size: 29, sound: .rockCrumble,
        points: [704, 1322, 955, 1262],
        lines: [
            FolkWords("A bone with the Hand face. The Hand came out wrong again. Pyrox threw it out with the rest.",
                      "Кость с гранью Рука. Рука опять не вышла. Пирокс выбросил её к остальным."),
            FolkWords("The carver calls it waste. The mill calls it grain.",
                      "Резчик считает это браком. Мельница считает это сырьём."),
            FolkWords("Warm. Forty years out of the oven and still warm.",
                      "Тёплая. Сорок лет как из печи."),
        ],
        book: "the-two-bones"
    )

    static let box = WorldFolkKind(
        id: "box", name: FolkWords("The Shortfall", "Недостача"),
        size: 28, sound: .shellShuffle,
        points: [432, 1772, 165, 1798],
        lines: [
            FolkWords("It added up to the last coin. Now it will not.",
                      "Сошлось до последней монеты. Теперь не сойдётся."),
            FolkWords("The box clicked and wrote your name down. There is one bead more on it.",
                      "Ящик щёлкнул и записал твоё имя. На счётах стало одной костяшкой больше."),
            FolkWords("The Reckoners will come back and count again. It is the one thing they are sure of.",
                      "Счетоводы вернутся и пересчитают. Это единственное, в чём они уверены."),
        ],
        book: "the-great-wheel"
    )

    static let ears = WorldFolkKind(
        id: "ears", name: FolkWords("Good Listeners", "Ушастые"),
        size: 29, sound: .magicShimmer,
        points: [92, 1140, 430, 1010, 240, 1128],
        lines: [
            FolkWords("They heard you coming. They repeat in somebody else's voice: “Edric is still aboard. He will not give up the chest. He will tell it.”",
                      "Слышали, как ты подходил. Повторяют чужим голосом: «Эдрик всё ещё на борту. Сундук он не отдаст. Он его расскажет»."),
            FolkWords("They whisper: “Whoever first said to cut is the loudest at keeping quiet.”",
                      "Шепчут: «Кто первым предложил резать, тот громче всех молчит»."),
            FolkWords("They whisper in your voice. You have not said it yet.",
                      "Шепчут твоим голосом. Ты этого ещё не говорил."),
        ],
        book: "fungal-grotto"
    )

    static let clam = WorldFolkKind(
        id: "clam", name: FolkWords("The Smile", "Улыбка"),
        size: 26, sound: .teethClatter,
        points: [868, 1772, 492, 1372],
        lines: [
            FolkWords("The teeth are human. Whose, the sea does not remember. The sea gives little back.",
                      "Зубы человечьи. Чьи, море не помнит. Море вообще мало что отдаёт."),
            FolkWords("The tongue held out a coin and is waiting for a tip.",
                      "Язык подал монету и ждёт чаевых."),
            FolkWords("It was smiling before you came.",
                      "Улыбалась ещё до того, как ты подошёл."),
        ],
        book: "abyssal-depths"
    )
}

// MARK: - Painted things

/// Painted on the land already: it only answers a finger.
struct WorldPaintedThing: Equatable {
    let id: String
    let x: Double
    let y: Double
    let reach: Double
    let name: FolkWords
    let line: FolkWords
    let sound: SFX

    static func == (a: WorldPaintedThing, b: WorldPaintedThing) -> Bool { a.id == b.id }

    static let all: [WorldPaintedThing] = [
        WorldPaintedThing(
            id: "skull", x: 925, y: 456, reach: 22,
            name: FolkWords("The Skull by the Road", "Череп у дороги"),
            line: FolkWords("It clicked its teeth. It meant to say where the treasure is. It thought better of it.",
                            "Щёлкнул зубами. Хотел сказать, где клад. Передумал."),
            sound: .teethClatter
        ),
        WorldPaintedThing(
            id: "cage1", x: 547, y: 118, reach: 24,
            name: FolkWords("The Cage on the Wall", "Клетка на стене"),
            line: FolkWords("Hanged for being late to his fight. He hangs on time.",
                            "Повешен за опоздание на бой. Висит вовремя."),
            sound: .chainRattle
        ),
        WorldPaintedThing(
            id: "cage2", x: 947, y: 114, reach: 24,
            name: FolkWords("The Cage on the Wall", "Клетка на стене"),
            line: FolkWords("Empty. The city is counting on you.",
                            "Пустая. Город надеется на тебя."),
            sound: .chainRattle
        ),
    ]
}

// MARK: - The page they are painted on

/// `world-folk`: every strip of frames, packed by `scripts/world_folk_assets.py`, which prints
/// this table. `<id>` from the side, `-f` and `-b` front and back, `-df` and `-db` three-quarter;
/// four frames each. `f-<id>`: a find, shut and open.
enum WorldFolkArt {
    static let page = SIMD2<Float>(2048, 3232)
    static let gap: Float = 8

    /// The first frame: x, y, width, height.
    static let strips: [String: SIMD4<Float>] = [
        "beetle": SIMD4(1628, 1901, 86, 81),
        "beetle-b": SIMD4(8, 2088, 82, 77),
        "beetle-db": SIMD4(8, 3068, 94, 79),
        "beetle-df": SIMD4(416, 3068, 112, 79),
        "beetle-f": SIMD4(1542, 2002, 90, 77),
        "cart": SIMD4(8, 782, 261, 237),
        "cart-b": SIMD4(1080, 268, 167, 237),
        "cart-db": SIMD4(8, 525, 236, 249),
        "cart-df": SIMD4(8, 268, 260, 249),
        "cart-f": SIMD4(1176, 8, 147, 237),
        "crab": SIMD4(8, 2002, 95, 78),
        "crab-b": SIMD4(912, 2002, 103, 78),
        "crab-db": SIMD4(896, 3068, 104, 78),
        "crab-df": SIMD4(1344, 3068, 112, 78),
        "crab-f": SIMD4(420, 2002, 115, 78),
        "crow": SIMD4(632, 1901, 90, 90),
        "crow-b": SIMD4(812, 2088, 105, 72),
        "crow-db": SIMD4(1136, 2961, 94, 81),
        "crow-df": SIMD4(1544, 2961, 90, 81),
        "crow-f": SIMD4(368, 2088, 103, 72),
        "dead": SIMD4(876, 1027, 126, 177),
        "dead-b": SIMD4(8, 1257, 104, 177),
        "dead-db": SIMD4(8, 2468, 121, 177),
        "dead-df": SIMD4(524, 2468, 124, 177),
        "dead-f": SIMD4(1412, 1027, 99, 177),
        "deep": SIMD4(8, 8, 284, 252),
        "dog": SIMD4(8, 1901, 148, 93),
        "dog-b": SIMD4(1048, 1761, 60, 104),
        "dog-db": SIMD4(8, 2961, 123, 99),
        "dog-df": SIMD4(532, 2961, 143, 99),
        "dog-f": SIMD4(1732, 1442, 49, 104),
        "f-bag": SIMD4(1836, 1257, 89, 102),
        "f-box": SIMD4(1414, 1901, 99, 84),
        "f-clam": SIMD4(1356, 2002, 85, 78),
        "f-ears": SIMD4(1222, 1901, 88, 87),
        "f-hand": SIMD4(1754, 1761, 91, 90),
        "f-husk": SIMD4(1796, 8, 117, 117),
        "f-ice": SIMD4(1320, 1761, 113, 96),
        "f-jar": SIMD4(1562, 1761, 88, 93),
        "f-nest": SIMD4(1780, 268, 109, 111),
        "f-slag": SIMD4(1024, 1901, 91, 87),
        "leg": SIMD4(672, 1761, 86, 105),
        "leg-b": SIMD4(1840, 1027, 34, 105),
        "leg-db": SIMD4(1792, 2238, 55, 113),
        "leg-df": SIMD4(1376, 2817, 85, 113),
        "leg-f": SIMD4(1836, 525, 29, 105),
        "miner": SIMD4(8, 1442, 110, 156),
        "miner-b": SIMD4(880, 1442, 96, 156),
        "miner-db": SIMD4(8, 2653, 101, 156),
        "miner-df": SIMD4(444, 2653, 109, 156),
        "miner-f": SIMD4(480, 1442, 92, 156),
        "pilgrim": SIMD4(1296, 1442, 101, 147),
        "pilgrim-b": SIMD4(364, 1606, 83, 147),
        "pilgrim-db": SIMD4(912, 2653, 87, 147),
        "pilgrim-df": SIMD4(1292, 2653, 92, 147),
        "pilgrim-f": SIMD4(8, 1606, 81, 147),
        "shadow": SIMD4(984, 525, 205, 222),
        "shadow-b": SIMD4(8, 1027, 209, 222),
        "shadow-db": SIMD4(8, 2238, 216, 222),
        "shadow-df": SIMD4(904, 2238, 214, 222),
        "shadow-f": SIMD4(1084, 782, 206, 222),
        "shaving": SIMD4(8, 2173, 87, 57),
        "shaving-b": SIMD4(1544, 2088, 59, 66),
        "shaving-db": SIMD4(1692, 2653, 81, 61),
        "shaving-df": SIMD4(8, 3155, 85, 61),
        "shaving-f": SIMD4(1264, 2088, 62, 66),
        "stump": SIMD4(8, 1761, 158, 132),
        "stump-b": SIMD4(1296, 1606, 153, 139),
        "stump-db": SIMD4(8, 2817, 168, 136),
        "stump-df": SIMD4(712, 2817, 158, 136),
        "stump-f": SIMD4(728, 1606, 134, 139),
        "thawed": SIMD4(456, 1257, 160, 162),
        "thawed-b": SIMD4(1488, 1257, 79, 162),
        "thawed-db": SIMD4(1052, 2468, 104, 162),
        "thawed-df": SIMD4(1500, 2468, 108, 162),
        "thawed-f": SIMD4(1128, 1257, 82, 162),
    ]

    /// Where the body stands in each frame: how far the frame moves to the right and down, pixels
    /// of the page. The frames were cut by the outline, axe and cloak included, and without this
    /// the body jumps with every step. Printed by `scripts/world_folk_anchors.py`.
    static let anchors: [String: [SIMD2<Float>]] = [
        "beetle": [SIMD2(-0.5, 1), SIMD2(-1.5, 2), SIMD2(10.5, 0), SIMD2(-0.5, 0)],
        "beetle-b": [SIMD2(0.2, 0), SIMD2(1.2, 0), SIMD2(1.2, 0), SIMD2(-0.8, 0)],
        "beetle-db": [SIMD2(1.6, 1), SIMD2(0.6, 1), SIMD2(0.6, 0), SIMD2(0.6, 1)],
        "beetle-df": [SIMD2(0.8, 2), SIMD2(-0.2, 4), SIMD2(0.8, 0), SIMD2(0.8, 0)],
        "beetle-f": [SIMD2(0.2, 0), SIMD2(0.2, 2), SIMD2(0.2, 0), SIMD2(1.2, 0)],
        "cart": [SIMD2(21.8, 0), SIMD2(21.8, 0), SIMD2(20.8, 0), SIMD2(20.8, 0)],
        "cart-b": [SIMD2(0.5, 0), SIMD2(0.5, 2), SIMD2(0.5, 0), SIMD2(0.5, 0)],
        "cart-db": [SIMD2(0.5, 0), SIMD2(0.5, 0), SIMD2(0.5, 0), SIMD2(0.5, 0)],
        "cart-df": [SIMD2(0.6, 0), SIMD2(0.6, 2), SIMD2(0.6, 0), SIMD2(0.6, 2)],
        "cart-f": [SIMD2(0.2, 0), SIMD2(0.2, 0), SIMD2(0.2, 0), SIMD2(1.2, 0)],
        "crab": [SIMD2(3.1, 0), SIMD2(5.1, 1), SIMD2(5.6, 0), SIMD2(-3.9, 2)],
        "crab-b": [SIMD2(0.3, 0), SIMD2(1.3, 0), SIMD2(0.3, 0), SIMD2(0.3, 0)],
        "crab-db": [SIMD2(3.2, 0), SIMD2(-2.8, 1), SIMD2(1.2, 0), SIMD2(-1.8, 1)],
        "crab-df": [SIMD2(2.8, 0), SIMD2(4.8, 2), SIMD2(0.8, 1), SIMD2(-0.2, 1)],
        "crab-f": [SIMD2(0.0, 0), SIMD2(0.0, 2), SIMD2(0.0, 2), SIMD2(2.0, 1)],
        "crow": [SIMD2(0.0, 0), SIMD2(-4.0, 0), SIMD2(-3.7, 0), SIMD2(0.7, 0)],
        "crow-b": [SIMD2(0.5, 0), SIMD2(0.6, 0), SIMD2(0.5, 0), SIMD2(0.4, 0)],
        "crow-db": [SIMD2(10.1, 0), SIMD2(7.3, 0), SIMD2(-0.1, 0), SIMD2(5.2, 0)],
        "crow-df": [SIMD2(0.7, 0), SIMD2(5.2, 0), SIMD2(5.1, 0), SIMD2(4.2, 0)],
        "crow-f": [SIMD2(0.5, 0), SIMD2(0.5, 0), SIMD2(0.4, 0), SIMD2(0.4, 0)],
        "dead": [SIMD2(4.7, 4), SIMD2(3.7, 0), SIMD2(2.7, 2), SIMD2(2.7, 0)],
        "dead-b": [SIMD2(1.2, 0), SIMD2(0.2, 1), SIMD2(0.2, 0), SIMD2(0.2, 0)],
        "dead-db": [SIMD2(4.8, 2), SIMD2(4.8, 0), SIMD2(5.8, 2), SIMD2(4.8, 0)],
        "dead-df": [SIMD2(8.2, 4), SIMD2(7.2, 0), SIMD2(6.2, 3), SIMD2(5.2, 0)],
        "dead-f": [SIMD2(0.8, 0), SIMD2(-0.2, 1), SIMD2(0.8, 0), SIMD2(0.8, 0)],
        "dog": [SIMD2(-4.6, 0), SIMD2(-5.2, 0), SIMD2(-7.9, 0), SIMD2(-3.7, 0)],
        "dog-b": [SIMD2(0.5, 0), SIMD2(0.6, 0), SIMD2(0.5, 0), SIMD2(0.6, 0)],
        "dog-db": [SIMD2(-2.7, 0), SIMD2(-5.3, 0), SIMD2(-0.8, 0), SIMD2(-5.3, 0)],
        "dog-df": [SIMD2(-7.5, 0), SIMD2(-7.0, 0), SIMD2(-8.3, 0), SIMD2(-4.3, 0)],
        "dog-f": [SIMD2(0.5, 0), SIMD2(0.6, 0), SIMD2(0.6, 0), SIMD2(0.5, 0)],
        "miner": [SIMD2(-0.1, 2), SIMD2(2.9, 0), SIMD2(1.9, 3), SIMD2(0.9, 0)],
        "miner-b": [SIMD2(0.5, 0), SIMD2(0.5, 1), SIMD2(0.5, 0), SIMD2(0.5, 1)],
        "miner-db": [SIMD2(5.9, 0), SIMD2(7.9, 0), SIMD2(4.9, 5), SIMD2(7.9, 0)],
        "miner-df": [SIMD2(1.8, 2), SIMD2(2.8, 0), SIMD2(3.8, 3), SIMD2(0.8, 0)],
        "miner-f": [SIMD2(0.8, 1), SIMD2(0.8, 0), SIMD2(-0.2, 0), SIMD2(0.8, 0)],
        "pilgrim": [SIMD2(3.1, 2), SIMD2(9.1, 0), SIMD2(3.1, 2), SIMD2(5.8, 0)],
        "pilgrim-b": [SIMD2(0.5, 0), SIMD2(-0.5, 0), SIMD2(1.5, 2), SIMD2(0.5, 0)],
        "pilgrim-db": [SIMD2(2.5, 2), SIMD2(6.5, 0), SIMD2(2.5, 1), SIMD2(6.5, 0)],
        "pilgrim-df": [SIMD2(4.7, 1), SIMD2(7.7, 0), SIMD2(3.7, 0), SIMD2(7.7, 0)],
        "pilgrim-f": [SIMD2(1.2, 0), SIMD2(0.2, 0), SIMD2(1.2, 0), SIMD2(-0.8, 1)],
        "shadow": [SIMD2(8.7, 6), SIMD2(14.7, 1), SIMD2(6.7, 4), SIMD2(-3.4, 0)],
        "shadow-b": [SIMD2(-3.5, 15), SIMD2(3.5, 16), SIMD2(-2.5, 15), SIMD2(4.5, 15)],
        "shadow-db": [SIMD2(9.9, 4), SIMD2(15.9, 0), SIMD2(8.9, 0), SIMD2(14.9, 0)],
        "shadow-df": [SIMD2(10.0, 6), SIMD2(16.0, 1), SIMD2(7.0, 4), SIMD2(16.0, 0)],
        "shadow-f": [SIMD2(0.2, 2), SIMD2(1.2, 0), SIMD2(0.2, 0), SIMD2(0.2, 0)],
        "shaving": [SIMD2(-1.4, 0), SIMD2(-7.4, 0), SIMD2(-3.3, 0), SIMD2(0.3, 0)],
        "shaving-b": [SIMD2(0.5, 0), SIMD2(0.5, 0), SIMD2(0.5, 0), SIMD2(0.5, 0)],
        "shaving-db": [SIMD2(-6.4, 0), SIMD2(-2.3, 0), SIMD2(-7.7, 0), SIMD2(-2.6, 0)],
        "shaving-df": [SIMD2(-4.4, 0), SIMD2(-2.1, 0), SIMD2(-6.2, 0), SIMD2(-2.3, 0)],
        "shaving-f": [SIMD2(0.5, 0), SIMD2(0.4, 0), SIMD2(0.5, 0), SIMD2(0.5, 0)],
        "stump": [SIMD2(3.4, 0), SIMD2(2.4, 0), SIMD2(1.4, 0), SIMD2(0.6, 0)],
        "stump-b": [SIMD2(-1.3, 0), SIMD2(-0.3, 0), SIMD2(1.7, 0), SIMD2(1.7, 0)],
        "stump-db": [SIMD2(5.3, 0), SIMD2(1.3, 0), SIMD2(0.3, 0), SIMD2(-1.7, 0)],
        "stump-df": [SIMD2(7.7, 0), SIMD2(1.7, 0), SIMD2(4.7, 0), SIMD2(4.7, 0)],
        "stump-f": [SIMD2(-0.5, 0), SIMD2(0.5, 0), SIMD2(1.5, 0), SIMD2(0.5, 0)],
        "thawed": [SIMD2(-13.6, 0), SIMD2(6.4, 1), SIMD2(8.4, 0), SIMD2(-3.9, 0)],
        "thawed-b": [SIMD2(1.5, 1), SIMD2(0.5, 0), SIMD2(-0.5, 1), SIMD2(0.5, 0)],
        "thawed-db": [SIMD2(4.0, 2), SIMD2(2.0, 0), SIMD2(2.0, 6), SIMD2(1.0, 0)],
        "thawed-df": [SIMD2(-3.6, 4), SIMD2(4.4, 1), SIMD2(-0.6, 4), SIMD2(-0.6, 0)],
        "thawed-f": [SIMD2(0.8, 1), SIMD2(0.8, 1), SIMD2(0.8, 0), SIMD2(-0.2, 0)],
    ]
}
