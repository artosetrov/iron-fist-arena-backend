import Foundation

// MARK: - What Gretta says about the door

/// The quest of the door with a face in Gretta's talk (`TavernTalk`), one step at a time: the
/// question that moves it on wears the seal, everything else she can be asked stays plain.
/// Canon (Art, 2026-12-28): the forty-second well is under the tavern, the rats drank it dry
/// and grew together by the tails, the mask of the door was broken into seven.
enum FaceDoorTalk {
    private static func t(_ english: String, _ russian: String) -> String { TavernTalk.t(english, russian) }

    static func greeting(at stage: FaceDoorQuest.Stage?, level: Int) -> String? {
        switch stage {
        case .offered:
            level == 4 ? t("Level four, and still breathing. Rare. Sit down. There is work.",
                           "Четвёртый уровень, и до сих пор живой. Редкость. Сядь. Дело есть.")
                       : t("Still breathing. Rare. Sit down. There is work.", "До сих пор живой. Редкость. Сядь. Дело есть.")
        case .taken: t("Well? The jaw will not come to you.", "Ну? Челюсть сама не придёт.")
        case .knotSlain: t("You smell of rat. Good. The other half is in the nest.", "От тебя пахнет крысой. Хорошо. Вторая половина в гнезде.")
        case .jawWhole: t("Both halves. Take them to the door before they change their mind.", "Обе половины. Неси к двери, пока не передумали.")
        case .locked, .open, nil: nil
        }
    }

    /// Empty when she has nothing of it to say: not yet, or done.
    static func topics(at stage: FaceDoorQuest.Stage?) -> [CityTalk.Topic] {
        switch stage {
        case .offered: [work, mask]
        case .taken: [jaw, mask]
        case .knotSlain: [step("tavern.gretta.door.nest", t("Back to the nest", "Вернуться в гнездо"), .cellar), mask]
        case .jawWhole: [step("tavern.gretta.door.go", t("To the door", "К двери"), .door), mask]
        case .locked, .open, nil: []
        }
    }

    private static var work: CityTalk.Topic {
        CityTalk.Topic(
            id: "tavern.gretta.door.work",
            question: t("What work?", "Что за дело?"),
            answers: [t("There is a door under the city. A face is pressed into it. With a beak, like the one on this mask.",
                        "Под городом есть дверь. На ней вдавлено лицо. С клювом, вот как у этой маски.")],
            tale: [t("This one does not fit. I tried. The real one was broken into seven.", "Эта не подошла, я прикладывала. Настоящую раскололи на семь кусков."),
                   t("The jaw is enough for the door. It will ask for the rest itself, later.", "Двери хватит челюсти. Остальное она потом сама попросит.")],
            deed: TavernTalk.Deed.takeDoor.rawValue, deedTitle: t("I will find the jaw", "Найду челюсть"), isQuest: true)
    }

    private static var jaw: CityTalk.Topic {
        CityTalk.Topic(
            id: "tavern.gretta.door.jaw",
            question: t("Where is the jaw?", "Где челюсть?"),
            answers: [t("There are forty-one wells in the city. So it is written. The forty-second is in Grotmund's cellar.",
                        "Колодцев в городе сорок один. Так записано. Сорок второй у Гротмунда в погребе.")],
            tale: [t("It is dry. The rats drank it. Now they are down there, all at once. Grown together by the tails.",
                     "Он сухой. Его выпили крысы. Теперь они внизу, все сразу. Срослись хвостами."),
                   t("Half of the jaw they wear for their own. The other they hid in the nest. Take a torch.",
                     "Половину челюсти носят вместо своей. Вторую спрятали в гнезде. Факел возьми.")],
            deed: TavernTalk.Deed.cellar.rawValue, deedTitle: t("Down to the cellar", "Спуститься в погреб"), isQuest: true)
    }

    private static var mask: CityTalk.Topic {
        CityTalk.Topic(
            id: "tavern.gretta.door.mask",
            question: t("Whose mask is that?", "Чья это маска?"),
            answers: [t("Ask Grotmund. He will pretend he did not hear.", "Спроси Гротмунда. Он сделает вид, что не слышал.")])
    }

    /// Nothing left to say: the question is the step itself.
    private static func step(_ id: String, _ title: String, _ deed: TavernTalk.Deed) -> CityTalk.Topic {
        CityTalk.Topic(id: id, question: title, answers: [], deed: deed.rawValue, isDeed: true, isQuest: true)
    }
}
