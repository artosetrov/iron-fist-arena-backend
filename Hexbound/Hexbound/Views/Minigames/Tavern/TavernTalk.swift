import Foundation

extension CityTalk {
    /// A way out of a talk: a gold plate among the questions.
    struct Door {
        enum Way: Equatable { case room, descent, mine, person(TavernMap.Spot) }
        let title: String
        /// What lies behind it, in the asset catalog.
        let icon: String
        let way: Way
    }

    /// The narrator, when a secret is asked for before its level.
    static let tooEarly = "Too early. People come back to this later."
}

// MARK: - Who says what in the tavern

/// The tavern's people and things in talk (`NPCTalkPanel`). People keep the answers they give
/// elsewhere in the city (`CityTalk`) and have one or two of their own here. A thing is told
/// about by the narrator, in the words of its page in the Book.
///
/// The Russian is in `CityTalkRussian.swift`; `scripts/npc_voice/city_lines.py` reads this file
/// too: keep its literals as they are laid out.
enum TavernTalk {
    struct Speaker {
        let portrait: String
        let name: String
        /// The narrator's first words.
        let line: String
        var isThing = false
    }

    static func speaker(_ spot: TavernMap.Spot) -> Speaker {
        switch spot {
        case .grotmund: keeper("tavern")
        case .thorgul: keeper("mine")
        case .osric: walker("knight")
        case .thief: walker("thief")
        case .rat: walker("rat")
        case .mort: Speaker(portrait: CityTalk.portrait(ofWalker: "digger"), name: "Mort the Gravedigger",
                            line: "Forty years digging. Buries deeper than usual.")
        case .gretta: Speaker(portrait: "npc-dungeon", name: "Gretta",
                              line: "An old woman with a lantern. Not unkind and not kind: tired.")
        case .box: Speaker(portrait: "tavern-thing-box", name: "The Bone Lock",
                           line: "A box from the old burial pit. Mort dug it up and cannot open it.", isThing: true)
        case .helm: Speaker(portrait: "tavern-thing-helm", name: "Helm of Three Burials",
                            line: "It has been buried three times, with a new owner each time.", isThing: true)
        case .portrait: Speaker(portrait: "tavern-thing-portrait", name: "King Rothgar",
                                line: "The portrait was hung by decree. Grotmund wipes the frame. He does not touch the face.",
                                isThing: true)
        case .tapestry: Speaker(portrait: "tavern-thing-tapestry", name: "The Age of the Fist",
                                line: "Before people. Six of the First, and one who did not forget.", isThing: true)
        case .chalkHand: Speaker(portrait: "tavern-thing-chalk-hand", name: "The Chalk Hand",
                                 line: "Someone drew a hand in chalk. Five fingers, five crosses. Grotmund does not wipe it: people bet on it.",
                                 isThing: true)
        case .mug: Speaker(portrait: "tavern-thing-mug", name: "The Sixth Mug",
                           line: "He drank from it before a fight. It is washed every evening, and every morning there is blue in the bottom again.",
                           isThing: true)
        case .ledger: Speaker(portrait: "tavern-thing-ledger", name: "Grotmund's Ledger",
                              line: "Everyone who ever walked onto the sand is in it. Your level is the number of your line.", isThing: true)
        case .basin: Speaker(portrait: "tavern-thing-basin", name: "The Copper Basin",
                             line: "Forty Harvests the Remembering's fists were washed in it. The water was red every time. Not his.",
                             isThing: true)
        case .barrels: Speaker(portrait: "tavern-thing-barrels", name: "Barrels with the Crown",
                               line: "Water hauled in from beyond the pass, bought with the mine's gold.", isThing: true)
        case .vials: Speaker(portrait: "tavern-thing-vials", name: "The Vials", line: "Red in the vials. Somebody else's.", isThing: true)
        case .slab: Speaker(portrait: "tavern-thing-slab", name: "Fortune's Table",
                            line: "A stone from the Standing Stones. He knelt on it.", isThing: true)
        case .shards: Speaker(portrait: "tavern-thing-shards", name: "The Unidentified",
                              line: "The belongings of the unidentified Gretta takes to Snirk. It is not theft, it is procedure.", isThing: true)
        case .gold: Speaker(portrait: "tavern-thing-gold", name: "Gold Mine",
                            line: "The last sound shaft. The gold buys the king his water.", isThing: true)
        case .otherDoor, .ownDoor: Speaker(portrait: "tavern-thing-door", name: "Someone Else's Door",
                                           line: "Someone snores behind it. Grotmund lets in those who are already being bet on.", isThing: true)
        }
    }

    private static func keeper(_ id: String) -> Speaker {
        let keeper = CityTalk.keeper(id)
        return Speaker(portrait: keeper?.portrait ?? "", name: keeper?.name ?? "", line: keeper?.line ?? "")
    }

    private static func walker(_ id: String) -> Speaker {
        let walker = CityWalker.named(id)
        return Speaker(portrait: CityTalk.portrait(ofWalker: id), name: walker?.name ?? "", line: walker?.line ?? "")
    }

    /// What stands on the plate over a head.
    static func plate(of spot: TavernMap.Spot) -> String {
        switch spot {
        case .mort: "Mort"
        case .osric: "Sir Osric"
        default: speaker(spot).name
        }
    }

    // MARK: Questions

    static func topics(_ spot: TavernMap.Spot, hasRoom: Bool) -> [CityTalk.Topic] {
        switch spot {
        case .grotmund: [hasRoom ? room : key] + CityTalk.topics(forKeeper: "tavern") + [bone]
        case .gretta: gretta
        case .thorgul: [hands] + CityTalk.topics(forKeeper: "mine")
        case .osric: [toast] + CityTalk.topics(for: "knight")
        case .thief: CityTalk.topics(for: "thief")
        case .mort: [helmet] + CityTalk.topics(for: "digger")
        case .rat: CityTalk.topics(for: "rat")
        default: things[spot] ?? []
        }
    }

    private typealias Topic = CityTalk.Topic
    private typealias Door = CityTalk.Door

    private static let room = Topic(id: "tavern.room", question: "Do you rent rooms?",
        answers: ["Yours is upstairs, on the left. A bigger chest, a bigger room. I do not count what is in it."],
        door: Door(title: "Go Up to the Room", icon: "icon-chest", way: .room))

    private static let key = Topic(id: "tavern.key", question: "Do you rent rooms?",
        answers: ["To those who have something to keep. Buy a chest and the key is yours. Upstairs, on the left."],
        door: Door(title: "Choose a Chest", icon: "icon-chest", way: .room))

    private static let bone = Topic(id: "tavern.bone", question: "Did you pick the wrong palm on purpose?",
        answers: ["I made a mistake. Forty Harvests I watched, counted and waited for the year five came out together. Then I made a mistake."],
        book: "who-stole-the-bone", level: 45)

    private static let hands = Topic(id: "mine.hands", question: "Need hands?",
        answers: ["I do. Between fights. The cart does not wait."],
        door: Door(title: "To the Mine", icon: "icon-gold-mine", way: .mine))

    private static let toast = Topic(id: "knight.toast", question: "What are you drinking to?",
        answers: ["To the ones on ice. Nobody pours for them."])

    private static let helmet = Topic(id: "digger.helm", question: "Whose helmet is on the post?",
        answers: ["The town's. Hargrim fitted it for three. I buried three with it. And dug it up three times: property."],
        book: "helm-of-three-burials")

    private static let gretta: [Topic] = [
        Topic(id: "dungeon.down", question: "What is down there?",
              answers: ["There is always something down there."],
              door: Door(title: "Into the Descent", icon: "rush2-relic-lantern", way: .descent)),
        Topic(id: "dungeon.known", question: "How far do they know me?",
              answers: ["They know you as far as the catacombs. Past that you are just meat with a smell."]),
        Topic(id: "dungeon.here", question: "Why are you not at the gates?",
              answers: ["The gates are not locked. There is no need. The beer is here."]),
        Topic(id: "dungeon.tale", question: "Has anyone ever left for good?",
              answers: ["They have."],
              tale: ["He followed them.", "And then came back here. Angry."],
              book: "gretta-the-gate-guard"),
    ]

    private static let things: [TavernMap.Spot: [Topic]] = [
        .box: [
            Topic(id: "thing.box", question: "What lock is this?",
                  answers: ["Four bones, three tries. The city knows the order, and one of those who know is lying."],
                  tale: ["This is how the five peoples locked up what they hid from each other.",
                         "The order is remembered by those who did the burying, those who stood nearby and those who dreamed it. One of the three will lie."],
                  book: "the-bone-lock"),
            Topic(id: "thing.boxmort", question: "Ask Mort", answers: [],
                  door: Door(title: "Ask Mort", icon: "npc-city-digger", way: .person(.mort))),
        ],
        .helm: [
            Topic(id: "thing.helm", question: "Whose is it?",
                  answers: ["Hargrim mended it for three men. Mort buried it with three and dug it up three times: it is city property."],
                  tale: ["It fits well and protects honestly. The townspeople feel for its fourth owner in advance."],
                  book: "helm-of-three-burials"),
            Topic(id: "thing.helmmort", question: "Ask Mort", answers: [],
                  door: Door(title: "Ask Mort", icon: "npc-city-digger", way: .person(.mort))),
        ],
        .portrait: [
            Topic(id: "thing.king", question: "Who is he?",
                  answers: ["The first to understand why the dragon lay down. By noon he was building a platform."],
                  tale: ["For forty years he has decided who bleeds today, and the city is grateful: the walls stand.",
                         "He has never once walked onto the sand."],
                  book: "king-rothgar"),
            Topic(id: "thing.water", question: "Why is he holding water?",
                  answers: ["Water is carted to the castle in barrels from beyond the pass, once a week, under guard. There is no blue in the king."],
                  book: "rothgars-castle"),
            Topic(id: "thing.fear", question: "What does he fear?",
                  answers: ["Not the dragon."],
                  tale: ["If the Remembering dies, his blood in people will stop pulling toward the cave, and the city will have no more use for Rothgar.",
                         "That is why those who go to the door often do not arrive."],
                  book: "what-the-king-fears", level: 45),
        ],
        .tapestry: [
            Topic(id: "thing.fist", question: "What does it show?",
                  answers: ["The First did not rule and did not create. They fought, because they had nothing else to do."],
                  tale: ["The sixth lost more often than the others. Every loss he carved into himself.",
                         "After a thousand years there was nobody left for him to lose to."],
                  book: "the-age-of-the-fist"),
            Topic(id: "thing.hood", question: "Who is the hooded one?",
                  answers: ["The Remembering. Only the Church still says 'god' in this city."],
                  tale: ["'He is not evil, son. The evil forget. This one remembers.' So says Grotmund."],
                  book: "he-who-remembers"),
            Topic(id: "thing.took", question: "What did he take?",
                  answers: ["From the humans he took names. From the orcs, rest. From the fourth people, death."],
                  tale: ["From the demons, the sky. From the beastfolk, the forest.",
                         "What was lost cannot be won back: he does not keep things. He remembers."],
                  book: "the-five-defeats"),
        ],
        .chalkHand: [
            Topic(id: "thing.hand", question: "What are the crosses?",
                  answers: ["The right hand of the Remembering. Cut into five fingers, one to each people."],
                  tale: ["By morning each people had swapped its own for a neighbour's, thinking it was taking the better one.",
                         "Gather the whole hand and the dragon's door will open."],
                  book: "the-right-hand"),
        ],
        .mug: [
            Topic(id: "thing.mug", question: "Look closer",
                  answers: ["Grotmund keeps it on the top shelf and pours for nobody from it."],
                  tale: ["For forty Harvests he served it with both hands. At the forty-first he served it with one: the other held the bone."],
                  book: "the-sixth-mug"),
        ],
        .ledger: [
            Topic(id: "thing.line", question: "Find your line",
                  answers: ["Your line is the last one. Name, bets for, bets against. The column 'how it ended' is still empty."],
                  book: "the-dark-horse"),
            Topic(id: "thing.ledger", question: "Look closer",
                  answers: ["Thick, greasy, bound in something of unclear origin. The landlord has kept it forty years."],
                  tale: ["The last page is marked with a knife, and that one he does not show."],
                  book: "grotmunds-ledger"),
            Topic(id: "thing.knife", question: "The knife in the book",
                  answers: ["The very one that cut the hand into fingers. Or one of the five very ones."],
                  tale: ["Whoever takes it begins to feel an extra finger on the right hand."],
                  book: "the-cutters-knife", level: 20),
        ],
        .basin: [
            Topic(id: "thing.basin", question: "Who washed them?",
                  answers: ["Attendant to the Remembering. Innkeeper now. Takes bets on everyone and places none."],
                  tale: ["For forty Harvests he watched people being broken and said nothing. At the forty-first he put the bone in the wrong palm.",
                         "He tells his version willingly, and there is not a word of a lie in it. It is just shorter than the night was."],
                  book: "grotmund"),
        ],
        .barrels: [
            Topic(id: "thing.wells", question: "Why not from a well?",
                  answers: ["There are forty-one, and every one is blue at the bottom."],
                  tale: ["People last four days without water. On the fifth everybody drinks, and drinks greedily."],
                  book: "the-wells"),
            Topic(id: "thing.crown", question: "Whose crown?",
                  answers: ["In the castle they drink water brought from outside, and there is not a drop of blue in the king."],
                  tale: ["The dragon has no interest in him. That is why he has something to lose."],
                  book: "king-rothgar"),
        ],
        .vials: [
            Topic(id: "thing.vials", question: "What is in them?",
                  answers: ["Blood drained from those who did not make it. Drink one and your measure comes back."],
                  tale: ["Only the body knows it is not yours: it will not take more than two a day and brings the third back up.",
                         "Snirk mentions this after the sale."],
                  book: "shop"),
        ],
        .slab: [
            Topic(id: "thing.slab", question: "Look closer",
                  answers: ["Grotmund carried it off that same night, alone, while the rest were dividing the hand."],
                  tale: ["The slab has a dent from a knee and one stain that will not scrub out.",
                         "Resting your elbows on it is not advised: by morning they are blue."],
                  book: "fortunes-table"),
            Topic(id: "thing.stones", question: "Where is it from?",
                  answers: ["Five stones, one for each people, and a sixth, fallen."],
                  tale: ["For four hundred years the best were led out there for the Harvest.",
                         "The ground inside the ring grows nothing and will not take the dead: what is buried lies on top by morning."],
                  book: "standing-stones"),
        ],
        .shards: [
            Topic(id: "thing.gretta", question: "Who is she?",
                  answers: ["She does not forbid and does not advise. She looks at your pass and says how far word of you has reached."],
                  book: "gretta-the-gate-guard"),
            Topic(id: "thing.askgretta", question: "Ask Gretta", answers: [],
                  door: Door(title: "Ask Gretta", icon: "npc-dungeon", way: .person(.gretta))),
        ],
        .gold: [
            Topic(id: "thing.gold", question: "Look closer",
                  answers: ["The orcs went looking for water without blue in it and found fire. There is no clean water under the mountain, but there is gold."],
                  tale: ["The foreman is so short of hands that he takes fighters between fights.",
                         "Sometimes a cart rolls out of the old workings that nobody loaded."],
                  book: "gold-mine"),
            Topic(id: "thing.askthorgul", question: "Ask Thorgul", answers: [],
                  door: Door(title: "Ask Thorgul", icon: "npc-mine", way: .person(.thorgul))),
        ],
        .otherDoor: [
            Topic(id: "thing.tavern", question: "About the tavern",
                  answers: ["Kept by the man who washed the Remembering's fists for forty Harvests."],
                  tale: ["Until the sixth level the door is shut, and it is not rudeness: nobody bets on the nameless."],
                  book: "tavern"),
        ],
    ]

    // MARK: The mannequin

    static func speaker(_ dress: TavernDress) -> Speaker {
        switch dress {
        case .sand: Speaker(portrait: dress.picture, name: "Sand Rags",
                            line: "What you first walked onto the sand in. It will not shake out: the sand there is blue a palm deep.",
                            isThing: true)
        case .city: Speaker(portrait: dress.picture, name: "City Steel",
                            line: "Iron and leather from the shop. Snirk sells what the previous owners left. They have not complained.",
                            isThing: true)
        case .rot: Speaker(portrait: dress.picture, name: "The Rot Sets",
                           line: "The first tier. It smells. You get used to it; the people around you do not.", isThing: true)
        case .frost: Speaker(portrait: dress.picture, name: "The Frost Sets",
                             line: "The second tier. The wearer is cold, but the enemy is colder.", isThing: true)
        case .eclipse: Speaker(portrait: dress.picture, name: "The Eclipse Sets",
                               line: "The third tier. The last thing worn before Skargath's hide.", isThing: true)
        }
    }

    static func topics(_ dress: TavernDress) -> [CityTalk.Topic] {
        switch dress {
        case .sand: [Topic(id: "thing.sand", question: "Where does it come from?",
                           answers: ["Bloodletting on a schedule. Everyone is let in."], book: "arena")]
        case .city: [Topic(id: "thing.steel", question: "Where does it come from?",
                           answers: ["Iron, leather and vials. What is in the vials is somebody else's."], book: "shop")]
        case .rot: [Topic(id: "thing.rot", question: "What does it give?",
                          answers: ["The hydra in the grotto grows two heads for one, and the sets from her work the same way: they endure, rot and grow back."],
                          book: "the-rot-sets")]
        case .frost: [Topic(id: "thing.frost", question: "What does it give?",
                            answers: ["The wyvern from the abyss breathes a mist that stops clocks. The sets from her do the same thing to people."],
                            book: "the-frost-sets")]
        case .eclipse: [Topic(id: "thing.eclipse", question: "What does it give?",
                              answers: ["Things made from the shadow dragon remember their owner badly and the enemy worse, but they know their job."],
                              book: "the-eclipse-sets")]
        }
    }

    // MARK: Remarks

    /// What a person drops to the room while nobody asks.
    static func remarks(_ spot: TavernMap.Spot) -> [String] {
        switch spot {
        case .mort: ["Hear that? Knocking.", "The city is dying. Business is up."]
        case .thief: ["I took nothing. Yet.", "What falls belongs to nobody."]
        case .grotmund: ["I am not topping you up.", "I take bets. I do not make them."]
        case .gretta: ["The lamp smokes.", "How far have they heard of you? Not far."]
        case .thorgul: ["Quota.", "The cart is full again."]
        case .osric: ["To the ones on ice!", "The leg is knocking. Let it."]
        default: []
        }
    }
}
