import Foundation
import simd

// MARK: - Sprites

/// One quad for `citySpriteVertex`. Mirrors `CitySprite` in City.metal.
struct CitySprite {
    var position: SIMD2<Float>
    var reach: SIMD2<Float>
    var source: SIMD4<Float> = .zero
    var color: SIMD4<Float>
    var kind: Float
    var angle: Float = 0
    var flap: Float = 0
    private var pad: Float = 0

    enum Kind: Float { case glow, dot, smoke, crow, picture, horizon, streak, ring, flake }

    init(_ kind: Kind, x: Double, y: Double, width: Double, height: Double, color: SIMD3<Float>, strength: Double,
         angle: Double = 0, flap: Double = 0, source: SIMD4<Float> = .zero) {
        position = SIMD2(Float(x), Float(y))
        reach = SIMD2(Float(width / 2), Float(height / 2))
        self.source = source
        self.color = SIMD4(color, Float(max(0, min(1, strength))))
        self.kind = kind.rawValue
        self.angle = Float(angle)
        self.flap = Float(flap)
    }
}

/// One step of a walker: where it lies in `city-atlas`, px, and where in it his body's
/// middle and his soles are. A walker is hung by these two, or he would jump sideways
/// from step to step.
struct CityStep {
    let source: SIMD4<Float>
    let middle: Float
    let foot: Float

    init(_ x: Float, _ y: Float, _ width: Float, _ height: Float, _ middle: Float, _ foot: Float) {
        source = SIMD4(x, y, width, height)
        self.middle = middle
        self.foot = foot
    }
}

/// Where each picture lies in `city-atlas`, px (printed by `scripts/city_assets.py`).
/// `steps`: four steps of a walk for every view of a walker, "-s" from the side (he
/// walks to the right), "-f" his front, "-b" his back (`scripts/city_walker_frames.py`).
private enum CityAtlas {
    static let moon = SIMD4<Float>(8, 8, 460, 460)
    static let clouds: [SIMD4<Float>] = [SIMD4(8, 1103, 420, 177), SIMD4(1180, 1080, 420, 191), SIMD4(1208, 228, 420, 208), SIMD4(436, 1277, 420, 175), SIMD4(8, 900, 420, 195)]
    static let cage = SIMD4<Float>(476, 8, 90, 230)
    static let steps: [String: [CityStep]] = [
        "doctor-s": [CityStep(1804, 657, 210, 205, 95.1, 202), CityStep(1636, 443, 205, 206, 91.7, 203), CityStep(1584, 657, 211, 205, 96.1, 202), CityStep(1208, 444, 203, 206, 89.9, 203)],
        "doctor-f": [CityStep(140, 476, 124, 206, 66.9, 203), CityStep(820, 228, 127, 211, 63.0, 208), CityStep(1904, 228, 123, 207, 55.6, 204), CityStep(1300, 8, 127, 212, 63.1, 209)],
        "thief-s": [CityStep(636, 1077, 157, 190, 91.1, 187), CityStep(820, 447, 136, 206, 71.9, 203), CityStep(436, 1078, 158, 189, 91.9, 186), CityStep(752, 661, 134, 204, 70.5, 201)],
        "thief-f": [CityStep(1636, 228, 125, 207, 65.7, 204), CityStep(1436, 8, 126, 212, 66.6, 209), CityStep(1772, 228, 124, 207, 65.1, 204), CityStep(1572, 8, 126, 212, 66.5, 209)],
        "thief-b": [CityStep(1884, 870, 115, 198, 59.4, 195), CityStep(1084, 228, 113, 211, 56.7, 208), CityStep(1036, 871, 114, 198, 58.0, 195), CityStep(1836, 8, 114, 212, 57.5, 209)],
        "rat-s": [CityStep(864, 1277, 239, 102, 140.5, 99), CityStep(1608, 1079, 198, 136, 102.5, 133), CityStep(1112, 1279, 242, 96, 144.0, 93), CityStep(1608, 1223, 198, 136, 102.5, 133)],
        "knight-s": [CityStep(1532, 870, 166, 201, 80.0, 198), CityStep(1420, 444, 156, 206, 72.1, 203), CityStep(1708, 870, 166, 201, 80.3, 198), CityStep(1104, 658, 157, 205, 73.0, 202)],
        "knight-f": [CityStep(464, 873, 161, 197, 75.8, 194), CityStep(952, 8, 165, 212, 81.1, 209), CityStep(636, 873, 168, 196, 82.7, 193), CityStep(1128, 8, 163, 212, 80.4, 209)],
        "digger-s": [CityStep(896, 661, 132, 203, 57.3, 200), CityStep(964, 447, 129, 206, 56.3, 203), CityStep(8, 690, 137, 202, 60.7, 199), CityStep(476, 448, 129, 206, 56.3, 203)],
        "digger-f": [CityStep(1272, 870, 121, 202, 51.8, 199), CityStep(576, 228, 113, 212, 48.5, 209), CityStep(1404, 870, 118, 202, 50.8, 199), CityStep(700, 228, 112, 212, 48.1, 209)],
        "butcher-s": [CityStep(812, 873, 194, 194, 123.5, 191), CityStep(1852, 443, 188, 206, 118.9, 203), CityStep(976, 1077, 195, 192, 126.3, 189), CityStep(1272, 658, 185, 204, 117.2, 201)],
        "butcher-f": [CityStep(272, 476, 183, 205, 109.9, 202), CityStep(576, 8, 179, 212, 104.3, 209), CityStep(272, 689, 184, 202, 111.1, 199), CityStep(764, 8, 179, 212, 104.4, 209)],
        "cultist-s": [CityStep(812, 1075, 156, 194, 91.2, 191), CityStep(8, 476, 124, 206, 61.4, 203), CityStep(1884, 1076, 156, 194, 91.0, 191), CityStep(616, 448, 126, 206, 63.8, 203)],
        "cultist-f": [CityStep(464, 662, 120, 203, 55.2, 200), CityStep(1708, 8, 119, 212, 53.4, 209), CityStep(592, 662, 118, 203, 53.4, 200), CityStep(956, 228, 119, 211, 53.4, 208)],
    ]
}

// MARK: - Talk

/// What a resident answers when asked. Up to three questions each; a rumour heard from
/// one resident opens a question at another. Text is the canon of 2026-12-25: the god's
/// blood is in the wells and in everyone, and the city bleeds it out in the arena.
struct CityTalk {
    struct Topic: Identifiable {
        let id: String
        let question: String
        /// More than one: one is picked each time.
        let answers: [String]
        /// The rumour that must be heard before this question shows.
        var needs: String?
        /// The rumour this answer gives.
        var gives: String?
        /// A piece of the world's story, told a line at a time after the answer.
        var tale: [String] = []
        /// The Book's entry this tale is about: heard once, it is written down.
        var book: String?
        /// A secret kept until the hero reaches this level.
        var level: Int?
        /// Something to do there, offered once the answer is said (the tavern: turn the
        /// bones, go up to the room): the host's id for it, and its words on the gold plate.
        var deed: String?
        var deedTitle: String?
        /// The question is the deed itself: a tap does it at once (after its answer, if any).
        var isDeed = false
        /// It moves a quest on: it wears the quest's seal until it has been heard (`QuestSeal`).
        var isQuest = false
    }

    /// Rumours heard on this device.
    private static let heardKey = "city.talk.heard"

    static var heard: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: heardKey) ?? [])
    }

    static func hear(_ rumour: String) {
        var all = heard
        guard all.insert(rumour).inserted else { return }
        UserDefaults.standard.set(all.sorted(), forKey: heardKey)
    }

    /// The questions this resident can be asked now.
    static func topics(for walker: String) -> [Topic] {
        let known = heard
        return (all[walker] ?? []).filter { $0.needs.map(known.contains) ?? true }
    }

    // MARK: The glove

    /// What a question of the Thief's does (`Topic.deed`): takes the glove, leads to the tavern.
    enum ThiefDeed: String { case glove, tavern }

    /// His first words once the glove is back with its owner.
    static let thiefAfter = "This bag? Not mine. That is, mine. The glove I gave back. That makes two things in my life. The first was a spoon."

    /// He is caught with the hero's glove (Art, 2026-12-30). `hasGlove`: it is still in his bag;
    /// false: given back, and he tells where he took it; nil: the server has not said.
    static func thiefTopics(hasGlove: Bool?) -> [Topic] {
        guard let hasGlove else { return topics(for: "thief") }
        let caught = hasGlove
            ? Topic(id: "thief.glove", question: "That is my glove!",
                    answers: ["All right, you caught me. Take it. And I had just got used to it."],
                    deed: ThiefDeed.glove.rawValue, isDeed: true, isQuest: true)
            : Topic(id: "thief.where", question: "Where did you get it?",
                    answers: ["In the tavern. It lay on your chest. On it, not in it. I could not get in."],
                    tale: ["Upstairs, on the left. The room is yours. Grotmund keeps the key.",
                           "Keep your things there. It is a good lock. I tried it three times."],
                    deed: ThiefDeed.tavern.rawValue, deedTitle: "To the tavern", isQuest: true)
        // Four questions at most: the one about the bag has had its answer.
        return [caught] + topics(for: "thief").filter { $0.id != "thief.bag" }
    }

    /// The half-length picture of a resident walking the city.
    static func portrait(ofWalker id: String) -> String { "npc-city-\(id)" }

    /// The questions the keeper of a building can be asked.
    static func topics(forKeeper id: String) -> [Topic] {
        let known = heard
        return (keeperTopics[id] ?? []).filter { $0.needs.map(known.contains) ?? true }
    }

    // MARK: Keepers of the buildings

    /// Whoever keeps a building: asked from that building's screen.
    struct Keeper {
        let id: String
        /// Their half-length picture in the asset catalog.
        let portrait: String
        let name: String
        /// What the Book says of them, shown before anything is asked.
        let line: String
        /// Head and shoulders, for the round button on their screen.
        var face: String { "\(portrait)-face" }
    }

    static func keeper(_ id: String) -> Keeper? { keepers[id] }

    private static let keepers: [String: Keeper] = [
        "arena": Keeper(id: "arena", portrait: "npc-arena", name: "Kazzar", line: "I read the list. I do not write it."),
        "shop": Keeper(id: "shop", portrait: "npc-merchant", name: "Snirk", line: "Everything here belonged to somebody. No complaints so far."),
        "market": Keeper(id: "market", portrait: "npc-scavenger", name: "Rix", line: "Shh. Fell off a cart. Do not ask which."),
        "tavern": Keeper(id: "tavern", portrait: "npc-tavern", name: "Grotmund", line: "I pour exactly. I count in my head."),
        "mine": Keeper(id: "mine", portrait: "npc-mine", name: "Thorgul", line: "Quota first. Talk after."),
        "chronicle": Keeper(id: "chronicle", portrait: "npc-chronicler", name: "Velmor", line: "Ink under my claws. One year missing from my books."),
        "herald": Keeper(id: "herald", portrait: "npc-herald", name: "The Herald", line: "I can say anything in a cheerful voice. Even this."),
        "finch": Keeper(id: "finch", portrait: "npc-finch", name: "Finch", line: "Three shells, one bone. Watch closely."),
        "fortuna": Keeper(id: "fortuna", portrait: "npc-fortuna", name: "Fortuna", line: "I wish you luck. Now check your pockets."),
        "umber": Keeper(id: "umber", portrait: "npc-sage", name: "Old Umber", line: "I read this board as if it were a will."),
    ]

    private static let keeperTopics: [String: [Topic]] = [
        "arena": [
            Topic(id: "arena.enough", question: "Was it enough today?",
                  answers: ["We find out tonight. If you wake up, it was enough."]),
            Topic(id: "arena.self", question: "Did you fight yourself?",
                  answers: ["Thirty years. Look at my hands: still blue. Nobody walks out of here. They are carried."]),
            Topic(id: "arena.tale", question: "Where did the arena come from?",
                  answers: ["On that night this was a square. They were killing each other on it over the hand of the Remembering."],
                  tale: ["The dragon had drunk five cities by then. He was coming for the sixth. And he lay down by the wall.",
                         "In the morning the king understood why. By noon he had a platform up. I was the third man onto it.",
                         "The first two I knew. Ask Mort where they are. He knew them too."],
                  book: "arena"),
        ],
        "shop": [
            Topic(id: "shop.whose", question: "Whose blood is in the vials?",
                  answers: ["Fresh. That is all you need to know, and all I need you to know."]),
            Topic(id: "shop.two", question: "Why only two a day?",
                  answers: ["The third comes back up. With the first two. I tested it. Not on myself."]),
            Topic(id: "shop.tale", question: "Why can I not buy a set?",
                  answers: ["Because it dies on my counter in a day. I tried. It smelled for a month."],
                  tale: ["The hide comes off the dragon's children: the hydra, the wyvern, the shadow one. It holds the blood of the Remembering.",
                         "Wear enough of it and you can carry more of that blood than a body should.",
                         "Why you would want to is not my business. I only regret that I cannot sell it."],
                  book: "the-brood-sets"),
        ],
        "market": [
            Topic(id: "market.water", question: "How much for water?",
                  answers: ["A mouthful costs a knife. A cup costs a hand. Whose hand, we can discuss."]),
            Topic(id: "market.finger", question: "Sell me the finger.",
                  answers: ["It is not for sale. It is for rent. Three have taken it. One brought it back."]),
            Topic(id: "market.tale", question: "Whose finger is it?",
                  answers: ["It came off the hand of the Remembering. And it is not the one we were given. That is the joke."],
                  tale: ["Five peoples, five fingers. One each. Fair.",
                         "By morning every one of them had swapped his for a neighbour's. Each thought he was getting the better one.",
                         "So nobody holds his own. And nobody can say so without admitting he stole."],
                  book: "everybody-stole"),
        ],
        "tavern": [
            Topic(id: "tavern.served", question: "Did you really serve the Remembering?",
                  answers: ["Forty Harvests I washed his fists. The water in the basin was red every time. Not his."]),
            Topic(id: "tavern.back", question: "Will he come back?",
                  answers: ["He never left, lad. You drank him this morning."]),
            Topic(id: "tavern.tale", question: "Tell me about that night.",
                  answers: ["On the forty-first, five walked out together. He laughed. He did not care how many."],
                  tale: ["He held out his palm for his bone. I put it in another. The one that was closer.",
                         "It took a long time. He screamed once. There has been no shore there since.",
                         "That is all. I am not topping you up."],
                  book: "the-night-of-the-short-hand"),
        ],
        "mine": [
            Topic(id: "mine.cart", question: "Who loads the cart?",
                  answers: ["I do not ask. It is full. That is enough."]),
            Topic(id: "mine.shift", question: "What happened to the night shift?",
                  answers: ["Locked themselves in. Politely, with a note. Still making quota."]),
            Topic(id: "mine.tale", question: "What were you digging for?",
                  answers: ["Water. Water with no blue in it."],
                  tale: ["Nine years down. In the tenth the lower shift broke into something that was there before us.",
                         "The foreman stepped into the melt to plug it. He did not plug it. He is still down there, counting heads.",
                         "We found fire. And gold. The king likes gold: it buys his water."],
                  book: "orcs"),
        ],
        "chronicle": [
            Topic(id: "chronicle.second", question: "What is in the second book?",
                  answers: ["How much ran out of you. Not deeds, lad. Buckets."]),
            Topic(id: "chronicle.pages", question: "Where are the pages for the year of that night?",
                  answers: ["Torn out. Neatly. By somebody who can read and would rather others could not."]),
            Topic(id: "chronicle.tale", question: "What was the Harvest?",
                  answers: ["Once every ten years the Remembering came to the stones for the best."],
                  tale: ["Five peoples led their champions out. Whoever did not, he took a whole city instead.",
                         "He broke them one at a time. Slowly. In front of their own.",
                         "And from the people that lost he took what makes a people. Names. Rest. Death. The sky. A forest."],
                  book: "the-harvest"),
        ],
        "herald": [
            Topic(id: "herald.quota", question: "Why is the quota up again?",
                  answers: ["The dragon is stirring. Go and ask him yourself, if you like. I will wait."]),
            Topic(id: "herald.soot", question: "Is that soot on your sleeve?",
                  answers: ["Somebody has to go and look whether the dragon is asleep. It pays badly."]),
            Topic(id: "herald.tale", question: "What is this dragon?",
                  answers: ["Skargath. Older than the city. He slept underground and bothered nobody."],
                  tale: ["Then the blood of the Remembering ran down to him. Now he is blue, and meat will not fill him.",
                         "He drank five cities in one night. The walls are still standing. The people are still sitting. Dry.",
                         "While you fight, he dozes. So fight."],
                  book: "skargath-the-blue-hunger"),
        ],
        "finch": [
            Topic(id: "finch.where", question: "Where is the bone?",
                  answers: ["Under the middle one. No? Then under the one you were not watching."]),
            Topic(id: "finch.honest", question: "Ever lost honestly?",
                  answers: ["Once. He came back the next day. Since then that is the only way I lose."]),
            Topic(id: "finch.tale", question: "What did your grandfather do?",
                  answers: ["They came to him that night with a hand and one question: where do we put this."],
                  tale: ["He showed them on three shells. Five fingers, five champions, and everybody watching closely.",
                         "One went to sea. One into a mine. One to market. One into a belly. One onto a throne.",
                         "We have shown it for money ever since. Nobody has noticed that it is a map."],
                  book: "the-right-hand"),
        ],
        "fortuna": [
            Topic(id: "fortuna.honest", question: "Is the wheel honest?",
                  answers: ["More honest than the Great one. On mine, people sometimes win."]),
            Topic(id: "fortuna.stubborn", question: "Why is it stubborn today?",
                  answers: ["There is a lot of the Remembering in the air today. On days like this I would not breathe through my mouth."]),
            Topic(id: "fortuna.tale", question: "Why did you leave the Reckoners?",
                  answers: ["They were counting when it would all end. I counted what could be made from it."],
                  tale: ["They built a machine to add up every blow of the Remembering in four hundred years.",
                         "It added them up. It did not like the answer. It locked the doors.",
                         "The answer was sent to the city in a letter. The letter lies in a field, inside a fallen giant."],
                  book: "the-reckoners"),
        ],
        "umber": [
            Topic(id: "umber.long", question: "How long will this last?",
                  answers: ["Gyrrax worked it out. Then he locked himself in. I would not repeat the question."]),
            // The end of the omen's lead: the cultist has to be asked first.
            Topic(id: "umber.stranger", question: "The hand on the waste ground is not the Remembering's. Whose is it?",
                  answers: ["The Remembering was a wall. A wall stands in front of someone. I would not repeat that question either."],
                  needs: "stranger"),
            Topic(id: "umber.drink", question: "And if I do not drink?",
                  answers: ["You can. Four days. On the fifth everybody drinks, and drinks greedily."]),
            Topic(id: "umber.tale", question: "Who is the Remembering?",
                  answers: ["There were six. They were called the First. The names of the others are gone."],
                  tale: ["He was not the strongest. He did not forget. Every blow he carved into his own bone.",
                         "Then he turned to us. Four hundred years of breaking the best. Everyone thought it was boredom.",
                         "So did I. Then I read what Gyrrax added up. I no longer think so."],
                  book: "he-who-remembers"),
        ],
    ]

    private static let all: [String: [Topic]] = [
        "digger": [
            Topic(id: "digger.knock", question: "Who is knocking down there?",
                  answers: ["Sir Osric's leg. He paid for a priest and a very short coffin."], gives: "leg"),
            Topic(id: "digger.deep", question: "Why so deep?",
                  answers: ["Shallow, it is back up by morning. Deep, by spring. I am buying time."]),
            Topic(id: "digger.busy", question: "Busy?",
                  answers: ["This city has been dying for forty years. Mine is the one trade looking up."]),
            Topic(id: "digger.tale", question: "Why does nothing stay buried here?",
                  answers: ["It is in the water. It has been in the water for forty years. You drank it this morning."],
                  tale: ["The blood of the Remembering. It ran into the wells on the night they tore his hand off.",
                         "Now it is in everyone. And a dead man with a lot of it in him does not like to lie still.",
                         "That is why you fight. You spill it on the sand, and the dragon in the cave stays asleep."],
                  book: "the-blood-in-the-wells"),
        ],
        "knight": [
            Topic(id: "knight.leg", question: "How did you lose the leg?",
                  answers: ["I did not fight for a year. So it fought for me. At night. With me."]),
            Topic(id: "knight.knock", question: "Your leg is knocking.",
                  answers: ["Tell it I am not waiting. It will hate that."], needs: "leg"),
            Topic(id: "knight.refuse", question: "Why did you refuse to fight?",
                  answers: ["I thought I could sit it out. Ask the ones in robes what comes of sitting longer."], gives: "finger"),
            Topic(id: "knight.tale", question: "What happens if you just refuse?",
                  answers: ["I refused. A whole year. I thought it would fade."],
                  tale: ["It does not fade. It gathers. In me it gathered in the leg.",
                         "The leg went blue. Then it started making its own decisions.",
                         "The king keeps the others who refused on ice. I was lucky. I only lost a leg."],
                  book: "sir-osric-the-legless"),
        ],
        "cultist": [
            Topic(id: "cultist.feed", question: "What do you feed it?",
                  answers: ["Volunteers. We ask twice. Nobody has refused the second time."]),
            Topic(id: "cultist.like", question: "Does it like the food?",
                  answers: ["It has no mouth. Forty years on, nobody wants to be the one who says so."]),
            Topic(id: "cultist.finger", question: "Why did it close a finger?",
                  answers: ["It is tired of waiting. We do not ask for what."], needs: "finger"),
            // Only for one who saw his shadow in a storm (`Omen`): it has its left hand.
            Topic(id: "cultist.shadow", question: "I saw the Remembering in the storm. He has his left hand.",
                  answers: ["Keep your voice down. Forty years we have not asked whose it is. We are not starting tonight."],
                  needs: Omen.rumour, gives: "stranger"),
            Topic(id: "cultist.tale", question: "Whose hand is it?",
                  answers: ["His right hand was cut into five fingers. Each people took one."],
                  tale: ["Ours is whole. Ours is a left hand.",
                         "We did not dig it up. It already stood there. It was already waiting.",
                         "We do not ask whose. We feed it. Recently it closed a finger."],
                  book: "the-night-feeders"),
        ],
        "butcher": [
            Topic(id: "butcher.sausage", question: "What is in the sausage?",
                  answers: ["Do you want the recipe or an alibi?"]),
            Topic(id: "butcher.fresh", question: "Is it fresh?",
                  answers: ["Today, yes. I did not ask what it was yesterday. Neither should you."]),
            Topic(id: "butcher.blue", question: "Why does the meat turn blue?",
                  answers: ["Everything here turns blue. Except the king. Think about which of us to fear."]),
            Topic(id: "butcher.tale", question: "Why is the king not blue?",
                  answers: ["Because he does not drink what you drink."],
                  tale: ["Barrels come over the pass once a week. Under guard. Straight up to the castle.",
                         "Forty years he has decided who bleeds today. Not once has it been him."],
                  book: "rothgars-castle"),
        ],
        "doctor": [
            Topic(id: "doctor.where", question: "Where do they go?",
                  answers: ["Light ones to the pit. Heavy ones to Snirk. The heavy ones still have some in them."]),
            Topic(id: "doctor.chains", question: "Why is that one in chains?",
                  answers: ["Missed his trial by dying. We held it anyway. He offered no defence."]),
            Topic(id: "doctor.fingers", question: "Why are you counting my fingers?",
                  answers: ["Habit. I am paid by the piece."]),
            Topic(id: "doctor.tale", question: "What is in the vials?",
                  answers: ["Somebody who did not make it. The heavy ones still have plenty in them."],
                  tale: ["I bring them to Snirk. He drains them. You buy it back by the vial.",
                         "Two a day, no more. The body knows it is not yours."],
                  book: "shop"),
        ],
        "thief": [
            Topic(id: "thief.bag", question: "What is in the bag?",
                  answers: ["Buttons, teeth and your glove. Found it. I swear on something of somebody else's."]),
            Topic(id: "thief.worth", question: "What is worth most here?",
                  answers: ["Water. A cup from the king's barrel costs what your helmet does. Head included."]),
            Topic(id: "thief.castle", question: "Ever robbed the castle?",
                  answers: ["Once. They drink there and do not glow. It scared me so much I put the spoon back."]),
            Topic(id: "thief.tale", question: "What is out past the wall?",
                  answers: ["Five cities, to the west. Gates open. Tables laid."],
                  tale: ["Everybody is still sitting there. Dry. Light as wasp nests.",
                         "The dragon did not burn them. He drank them. In one night.",
                         "I took a spoon from one. I put it back. I do not put things back."],
                  book: "the-dry-cities"),
        ],
        "rat": [
            Topic(id: "rat.know", question: "What do you know?",
                  // A rat squeaks (Art, 2026-12-30: "really squeaks, and does not talk"): the recordings are squeaks.
                  answers: ["Squeak.", "Squeak! Squeak.", "Squeak, squeak, squeak."]),
        ],
    ]
}

// MARK: - People

/// Somebody with business in the city. Walks a path there and back, and is never one
/// picture that slides: his steps are painted, from the side, from the front and, for
/// whoever walks away from us, from behind.
struct CityWalker {
    /// Which side of him is seen: his profile across the picture, his front down it and
    /// while he stands, his back up it.
    enum Side { case profile, front, back }

    let id: String
    let name: String
    let line: String
    /// Four steps of his walk for every side he has. Everybody has his profile; where a
    /// side was not painted he keeps his profile.
    fileprivate let steps: [Side: [CityStep]]
    /// City units to a pixel of his steps.
    fileprivate let grain: Double
    /// City units.
    fileprivate let height: Double
    fileprivate let speed: Double
    fileprivate let path: [SIMD2<Double>]
    /// Seconds at each end.
    fileprivate var rest: Double = 1.5
    fileprivate var lamp: SIMD3<Float>?
    fileprivate var isDrunk = false
    /// Bolts when tapped.
    fileprivate var isShy = false

    fileprivate var walked: Double = 0
    fileprivate var direction: Double = 1
    fileprivate var pause: Double = 0
    fileprivate var jump: Double = 0
    fileprivate var rush: Double = 0
    fileprivate(set) var place = SIMD2<Double>(0, 0)
    fileprivate var facing: Double = 1
    fileprivate var side: Side = .front
    /// How long he has been going another way than he is drawn. A turn waits a moment,
    /// or he would twitch at every bend of his road.
    fileprivate var turning: Double = 0
    /// Where he is in his stride, in steps of four. Starts on the one with his feet together.
    fileprivate var stride: Double = 1
    /// Where he is in his step. Wound on, never `time * pace`: a change of pace would throw him.
    fileprivate var beat: Double = 0
    /// 0 = stands, 1 = walks: the sway comes and goes.
    fileprivate var stir: Double = 0

    fileprivate init(_ id: String, name: String, line: String,
                     height: Double, speed: Double, path: [SIMD2<Double>]) {
        self.id = id
        var steps: [Side: [CityStep]] = [:]
        for (side, mark) in [(Side.profile, "s"), (Side.front, "f"), (Side.back, "b")] {
            if let walk = CityAtlas.steps["\(id)-\(mark)"], walk.count == 4 { steps[side] = walk }
        }
        self.steps = steps
        let tallest: Float = steps[.profile]?.map(\.source.w).max() ?? 200
        grain = height / Double(tallest)
        side = steps[.front] == nil ? .profile : .front
        self.name = name
        self.line = line
        self.height = height
        self.speed = speed
        self.path = path
    }

    /// The step he is drawn in.
    fileprivate var pose: CityStep? {
        guard let walk = steps[side] ?? steps[.profile] else { return nil }
        return walk[Int(stride) & 3]
    }

    /// The widest of the steps he is walking in, px: his shadow and his lamp keep one
    /// width while his legs go.
    fileprivate var girth: Float { (steps[side] ?? steps[.profile])?.map(\.source.z).max() ?? 0 }

    fileprivate var length: Double {
        zip(path, path.dropFirst()).reduce(0) { $0 + simd_distance($1.0, $1.1) }
    }

    fileprivate mutating func step(_ dt: Double, time: Double) {
        let total = length
        let hurry: Double = rush > 0 ? 3.4 : 1
        if pause > 0 {
            pause -= dt
        } else {
            let sway: Double = isDrunk ? 0.6 + 0.6 * sin(time * 1.7) : 1
            walked += direction * speed * hurry * sway * dt
            if walked >= total {
                (walked, direction, pause) = (total, -1, rest)
            } else if walked <= 0 {
                (walked, direction, pause) = (0, 1, rest)
            }
        }
        let isMoving = pause <= 0
        let pace: Double = !isMoving ? 1.6 : id == "rat" ? 22 : (rush > 0 ? 18 : 8)
        beat += pace * dt
        stir += ((isMoving ? 1 : 0) - stir) * min(1, dt * 8)
        rush = max(0, rush - dt)
        jump = max(0, jump - dt * 2.2)

        var left = walked
        var way = SIMD2<Double>(1, 0)
        for (a, b) in zip(path, path.dropFirst()) {
            let span = simd_distance(a, b)
            if left <= span || b == path.last {
                place = a + (b - a) * min(1, left / max(span, 0.01))
                way = (b - a) * direction
                facing = way.x >= 0 ? 1 : -1
                break
            }
            left -= span
        }

        // Which side of him is seen. He leaves his profile when the road runs steeper than
        // 45 degrees down or up the picture and comes back to it under 38: a road that
        // wavers around one angle must not flip him. Standing, he faces whoever looks.
        let steep: Double = atan2(abs(way.y), abs(way.x)) * 180 / Double.pi
        var wanted: Side = .profile
        if !isMoving {
            wanted = .front
        } else if steep > (side == .profile ? 45 : 38) {
            wanted = way.y > 0 ? .front : .back
        }
        if steps[wanted] == nil { wanted = .profile }
        turning = wanted == side ? 0 : turning + dt
        if turning > 0.16 { (side, turning) = (wanted, 0) }

        // His legs: a step for every quarter of his height he covers, never slower than a
        // shuffle (the slow ones would stand frozen in mid-stride) nor faster than the eye.
        if isMoving {
            let cadence: Double = min(12, max(2.6, speed * hurry / (height * 0.24)))
            stride = (stride + cadence * dt).truncatingRemainder(dividingBy: 4)
        } else {
            stride = 1
        }
    }

    fileprivate static let everyone: [CityWalker] = {
        let doctor = CityWalker("doctor", name: "The Collector",
            line: "Ten fingers. Good. Ignore the one waving from the cart: he waves at everybody.", height: 57, speed: 15,
            path: [SIMD2(470, 500), SIMD2(590, 512), SIMD2(705, 512), SIMD2(840, 452), SIMD2(930, 455),
                   SIMD2(1010, 498), SIMD2(1075, 470), SIMD2(1180, 430), SIMD2(1262, 402)])
        var thief = CityWalker("thief", name: "The Thief",
            line: "This bag? Not mine. That is, mine. The glove in it is yours, but I found it.", height: 46, speed: 44,
            path: [SIMD2(500, 478), SIMD2(600, 486), SIMD2(716, 494), SIMD2(735, 540), SIMD2(640, 560),
                   SIMD2(545, 530), SIMD2(500, 478)])
        thief.rest = 5
        thief.isShy = true
        thief.walked = 150
        var rat = CityWalker("rat", name: "The Rat",
            line: "Squeak! Squeak.", height: 30, speed: 78,
            path: [SIMD2(-40, 573), SIMD2(250, 572), SIMD2(520, 572), SIMD2(820, 571)])
        rat.rest = 6
        rat.isShy = true
        rat.walked = 600
        var knight = CityWalker("knight", name: "Sir Osric the Legless",
            line: "I refused to bleed for a year. It cost me a leg.", height: 52, speed: 9,
            path: [SIMD2(1168, 520), SIMD2(1226, 548), SIMD2(1296, 552), SIMD2(1240, 540)])
        knight.isDrunk = true
        knight.walked = 60
        var digger = CityWalker("digger", name: "The Gravedigger",
            line: "Hear the knocking down there? Ignore it. I do.", height: 50, speed: 8,
            path: [SIMD2(1640, 552), SIMD2(1712, 550), SIMD2(1790, 556)])
        digger.rest = 4
        digger.lamp = SIMD3(1, 0.69, 0.33)
        digger.walked = 90
        var butcher = CityWalker("butcher", name: "The Butcher",
            line: "Buy or move along. Stand here long enough and I will weigh you too.", height: 59, speed: 5,
            path: [SIMD2(628, 566), SIMD2(666, 562)])
        butcher.rest = 7
        var cultist = CityWalker("cultist", name: "The Night Feeder",
            line: "We feed the hand every night. Tonight it closed one finger.", height: 52, speed: 11,
            path: [SIMD2(1330, 262), SIMD2(1408, 282), SIMD2(1448, 296)])
        cultist.rest = 3
        cultist.lamp = SIMD3(0.69, 0.36, 1)
        cultist.walked = 40
        return [doctor, thief, rat, knight, digger, butcher, cultist]
    }()

    #if DEBUG
    /// A resident by name, for the pictures' walk (`CityPreviewView`).
    static func named(_ id: String) -> CityWalker? { everyone.first { $0.id == id } }
    #endif
}

// MARK: - The view

/// Turns city units into screen points for one frame. The sky was drawn on a
/// canvas 874 pt tall; `scale` stretches it to the phone.
struct CityLens {
    let view: CGSize
    let camera: WorldCamera
    let center: SIMD2<Double>
    let zoom: Double
    let scale: Double
    /// 0…1: how far along the city the camera stands.
    let pan: Double

    init(view: CGSize, camera: WorldCamera) {
        self.view = view
        self.camera = camera
        center = SIMD2(Double(camera.center.x), Double(camera.center.y))
        zoom = Double(camera.zoom)
        scale = Double(view.height) / 874
        let half = Double(view.width) / 2 / max(0.01, Double(view.height) / Double(CityMap.size.height))
        pan = (center.x - half) / max(1, Double(CityMap.size.width) - half * 2)
    }

    var width: Double { Double(view.width) }
    var height: Double { Double(view.height) }
    /// The canvas's width in its own points.
    var skyWidth: Double { width / scale }
    /// How far the sky slides up when the zoomed camera looks down.
    var rise: Double { (center.y - Double(CityMap.size.height) / 2) * zoom * 0.5 }

    func x(_ value: Double) -> Double { (value - center.x) * zoom + width / 2 }
    func y(_ value: Double) -> Double { (value - center.y) * zoom + height / 2 }

    func shows(_ x: Double, _ y: Double, margin: Double) -> Bool {
        x > -margin && x < width + margin && y > -margin && y < height + margin
    }

    static let moonRadius: Double = 58
    /// Screen pt.
    var moon: SIMD2<Double> { SIMD2((262 - pan * 190) * scale, 112 * scale - rise) }
}

// MARK: - Everything that moves

/// The people, the fires and what the weather brings. Steps once per frame and
/// lists the quads: behind the city, and over it.
struct CityLife {
    private struct Cloud {
        let picture: Int
        var x: Double
        let y: Double
        let width: Double
        let depth: Double
        let speed: Double
    }

    private struct Mote {
        var x: Double
        var y: Double
        var age: Double
        let speed: Double
        var seed: Double
        var size: Double = 1
        var source = 0
    }

    private struct Flock {
        var x: Double
        var y: Double
        let speed: Double
        let count: Int
        let seed: Double
    }

    private(set) var walkers = CityWalker.everyone
    private var clouds: [Cloud] = []
    private var veils: [Cloud] = []
    private var embers: [Mote] = []
    private var smoke: [Mote] = []
    private var wisps: [Mote] = []
    private var bubbles: [Mote] = []
    private var drops: [Mote] = []
    private var splashes: [Mote] = []
    private var flakes: [Mote] = []
    private var flocks: [Flock] = []

    // The storm.
    private var untilBolt: Double = 3
    private var bolt: Double = 0
    private var boltX: Double = 0
    private var boltSeed: Double = 0
    /// Set for one step when lightning strikes.
    private(set) var hasStruck = false
    /// This strike is his: the sockets on the horizon blaze (`Omen`).
    private(set) var isOmen = false
    private var quiet: Double = Omen.rest

    /// 0…1 of the light of a strike.
    var flash: Double { Omen.flash(bolt: bolt, isHis: isOmen) }

    init() {
        func pick(_ range: ClosedRange<Double>) -> Double { .random(in: range) }
        for i in 0..<9 {
            let n = Double(i)
            clouds.append(Cloud(picture: i % 5, x: pick(0...1), y: 40 + (n * 37).truncatingRemainder(dividingBy: 150),
                                width: pick(170...300), depth: 0.25 + Double(i % 3) * 0.16, speed: pick(0.004...0.009)))
        }
        for i in 0..<4 {
            let n = Double(i)
            veils.append(Cloud(picture: (i + 2) % 5, x: n / 4 + pick(0...0.1), y: 96 + (n * 61).truncatingRemainder(dividingBy: 110),
                               width: pick(300...420), depth: 0.5, speed: pick(0.007...0.012)))
        }
        embers = (0..<60).map { Mote(x: 0, y: 0, age: pick(0...1), speed: pick(0.22...0.52), seed: pick(0...9), source: $0 % CityMap.fires.count) }
        smoke = (0..<26).map { Mote(x: 0, y: 0, age: pick(0...1), speed: pick(0.06...0.11), seed: pick(0...9), source: $0 % CityMap.chimneys.count) }
        wisps = (0..<26).map { _ in Mote(x: pick(0...2000), y: pick(260...540), age: 0, speed: 0, seed: pick(0...9)) }
        bubbles = (0..<16).map { _ in Mote(x: pick(1250...1310), y: pick(450...495), age: pick(0...1), speed: 0.6, seed: 0) }
        // Rain and ash fall over the screen, not over the city: 0…1 of it.
        drops = (0..<170).map { _ in Mote(x: pick(0...1.3), y: pick(0...1), age: 0, speed: pick(900...1400), seed: 0, size: pick(14...32)) }
        splashes = (0..<46).map { _ in Mote(x: pick(0...2000), y: pick(380...570), age: pick(0...1), speed: 3, seed: 0) }
        flakes = (0..<120).map { _ in Mote(x: pick(0...1), y: pick(0...1), age: 0, speed: pick(18...56), seed: pick(0...9), size: pick(0.8...3)) }
        flocks = (0..<3).map { i -> Flock in
            let n = Double(i)
            return Flock(x: -200 - n * 500, y: 70 + n * 50, speed: 40 + n * 12, count: 4 + i, seed: n * 3)
        }
        for index in walkers.indices { walkers[index].step(0, time: 0) }
    }

    // MARK: Touch

    /// Whoever stands under the finger. `point` in city units, `zoom` pt per unit.
    func walker(at point: SIMD2<Double>, zoom: Double) -> CityWalker? {
        func away(_ walker: CityWalker) -> Double {
            simd_distance(walker.place - SIMD2(0, walker.height / 2), point)
        }
        return walkers
            .filter { away($0) < max(24 / zoom, $0.height * 0.55) }
            .min { away($0) < away($1) }
    }

    mutating func startle(_ id: String) {
        guard let index = walkers.firstIndex(where: { $0.id == id }) else { return }
        walkers[index].jump = 1
        if walkers[index].isShy {
            walkers[index].rush = 1.6
            walkers[index].pause = 0
        }
    }

    // MARK: Step

    mutating func step(_ dt: Double, time: Double, sky: CitySky) {
        hasStruck = false
        for index in walkers.indices { walkers[index].step(dt, time: time) }

        quiet += dt
        if sky.rain > 0.6, dt > 0 {
            untilBolt -= dt
            if untilBolt < 0 {
                untilBolt = .random(in: 6...14)
                bolt = 1
                boltX = .random(in: 40...340)
                boltSeed = .random(in: 0...99)
                isOmen = Omen.shows(after: quiet)
                if isOmen { quiet = 0 }
                hasStruck = true
            }
        }
        bolt = Omen.burn(bolt, step: dt, isHis: isOmen)
        if bolt <= 0 { isOmen = false }

        let push = 0.5 + Double(sky.wind) * 2.4
        for index in clouds.indices { clouds[index].x = (clouds[index].x + clouds[index].speed * push * dt).truncatingRemainder(dividingBy: 1) }
        for index in veils.indices { veils[index].x = (veils[index].x + veils[index].speed * push * dt).truncatingRemainder(dividingBy: 1) }

        for index in flocks.indices {
            flocks[index].x += flocks[index].speed * (1 + Double(sky.wind)) * dt
            if flocks[index].x > Double(CityMap.size.width) + 200 {
                flocks[index].x = -240
                flocks[index].y = .random(in: 60...260)
            }
        }
    }

    // MARK: Behind the city

    func back(_ lens: CityLens, time t: Double, sky: CitySky) -> [CitySprite] {
        var list: [CitySprite] = []
        let k = lens.scale
        let moon = lens.moon
        let side: Double = CityLens.moonRadius * 2 * k
        list.append(CitySprite(.picture, x: moon.x, y: moon.y, width: side, height: side, color: sky.moon,
                               strength: 1 - 0.55 * Double(sky.rain), source: CityAtlas.moon))
        for cloud in clouds { list.append(sprite(of: cloud, lens, strength: 0.55 * Double(sky.cloud))) }
        if bolt > 0.02 { lightning(lens, into: &list) }

        // The mountains and the god who died on them. Left of the picture its
        // mirror carries on.
        let left: Double = (372 - lens.pan * 848) * k
        let top: Double = -58 * k - lens.rise
        let wide: Double = 1250 * k
        let tall: Double = wide * 716 / 2048
        let haze = SIMD3(sky.horizon.x, sky.horizon.y, sky.horizon.z)
        let hazeStrength = max(0.1, Double(sky.horizon.w) - flash * 0.5)
        list.append(CitySprite(.horizon, x: left + wide / 2, y: top + tall / 2, width: wide, height: tall, color: haze,
                               strength: hazeStrength, source: SIMD4(0, 0, 1, 1)))
        if left > 0 {
            let part: Double = 0.4
            list.append(CitySprite(.horizon, x: left - wide * part / 2 + 0.5, y: top + tall / 2, width: wide * part, height: tall,
                                   color: haze, strength: hazeStrength, source: SIMD4(0, 0, -Float(part), 1)))
        }
        // The omen: for one strike he looks back, cold and wide awake.
        let gaze: Double = isOmen ? Omen.presence(bolt: bolt) : 0
        let pulse: Double = Double(sky.eyes) * (0.75 + 0.25 * sin(t * 2.1)) + gaze * 1.6
        let warm: SIMD3<Float> = sky.hex > 0.5 ? SIMD3(0.55, 1, 0.47) : SIMD3(1, 0.27, 0.12)
        let iris: SIMD3<Float> = gaze > 0.05 ? SIMD3(0.72, 0.86, 1) : warm
        for eye in [SIMD3<Double>(364, 240, 30), SIMD3<Double>(405, 180, 32)] {
            let x = left + eye.x * k, y = top + eye.y * k
            let socket: Double = eye.z * 2 * k * (1 + 0.8 * gaze)
            list.append(CitySprite(.glow, x: x, y: y, width: socket, height: socket, color: iris, strength: pulse))
            list.append(CitySprite(.glow, x: x, y: y, width: 18 * k, height: 18 * k, color: SIMD3(1, 0.86, 0.67), strength: pulse))
        }
        for cloud in veils { list.append(sprite(of: cloud, lens, strength: 0.34 * Double(sky.cloud))) }
        return list
    }

    private func sprite(of cloud: Cloud, _ lens: CityLens, strength: Double) -> CitySprite {
        let picture = CityAtlas.clouds[cloud.picture]
        let span: Double = lens.skyWidth + cloud.width * 2
        let drift: Double = cloud.x * span - lens.pan * 1606 * cloud.depth
        let x: Double = (drift + span * 4).truncatingRemainder(dividingBy: span) - cloud.width / 2
        let height: Double = cloud.width * Double(picture.w / picture.z)
        return CitySprite(.picture, x: x * lens.scale, y: cloud.y * lens.scale - lens.rise,
                          width: cloud.width * lens.scale, height: height * lens.scale,
                          color: SIMD3(1, 1, 1), strength: strength, source: picture)
    }

    private func lightning(_ lens: CityLens, into list: inout [CitySprite]) {
        let k = lens.scale
        let strength = min(1, bolt * 1.3)
        var from = SIMD2<Double>(boltX / 402 * lens.skyWidth, 0)
        func segment(_ a: SIMD2<Double>, _ b: SIMD2<Double>) {
            let middle = (a + b) / 2 * k
            let length = simd_distance(a, b) * k
            let angle = atan2(b.y - a.y, b.x - a.x)
            for (thick, light) in [(16.0, 0.18), (3.0, 1.0)] {
                list.append(CitySprite(.streak, x: middle.x, y: middle.y - lens.rise, width: length * 1.5, height: thick * k * 0.7,
                                       color: SIMD3(0.88, 0.93, 1), strength: strength * light, angle: angle))
            }
        }
        for i in 0..<11 {
            let n = Double(i)
            let to = from + SIMD2(sin(boltSeed * (n + 1) * 7.3) * 21, 21)
            segment(from, to)
            if i == 4 || i == 6 { segment(to, to + SIMD2(24 * sin(boltSeed + n), 26)) }
            from = to
        }
    }

    // MARK: Over the city

    mutating func front(_ lens: CityLens, time t: Double, step dt: Double, sky: CitySky) -> [CitySprite] {
        var list: [CitySprite] = []
        list.reserveCapacity(420)
        people(lens, t, sky, into: &list)
        lights(lens, t, dt, sky, into: &list)
        air(lens, t, dt, sky, into: &list)
        return list
    }

    private func people(_ lens: CityLens, _ t: Double, _ sky: CitySky, into list: inout [CitySprite]) {
        let z = lens.zoom
        // The hanged man on the mine's crane.
        let hook = SIMD2(lens.x(152), lens.y(284))
        if lens.shows(hook.x, hook.y, margin: 80 * z) {
            let tall: Double = 58 * z
            let swing: Double = sin(t * 1.3) * (0.07 + Double(sky.wind) * 0.12)
            list.append(CitySprite(.picture, x: hook.x - sin(swing) * tall / 2, y: hook.y + cos(swing) * tall / 2,
                                   width: tall * 90 / 230, height: tall, color: SIMD3(1, 1, 1), strength: 1,
                                   angle: swing, source: CityAtlas.cage))
        }
        let light = Float(0.86 * (Double(sky.tint.y) * 0.5 + 0.5) + flash * 0.8)
        for walker in walkers.sorted(by: { $0.place.y < $1.place.y }) {
            let x = lens.x(walker.place.x), y = lens.y(walker.place.y)
            guard lens.shows(x, y, margin: 60 * z) else { continue }
            guard let step = walker.pose else { continue }
            // A pixel of his steps in points of the screen.
            let px: Double = walker.grain * z
            let tall: Double = walker.height * z
            let wide: Double = Double(step.source.z) * px
            let high: Double = Double(step.source.w) * px
            let isTurned = walker.side == .profile && walker.facing < 0
            let beat = walker.beat, stir = walker.stir
            let leap: Double = sin(walker.jump * Double.pi) * tall * 0.5
            let across: Double = Double(walker.girth) * px
            list.append(CitySprite(.smoke, x: x, y: y, width: across * 1.05, height: tall * 0.22, color: .zero, strength: 0.7))
            if let lamp = walker.lamp {
                // The lantern and the bowl: ahead of him in profile, on our right when he faces us.
                let reach: Double = walker.side == .profile ? walker.facing * 0.32 : 0.3
                list.append(CitySprite(.glow, x: x + reach * across, y: y - tall * 0.45, width: tall * 2.2, height: tall * 2.2,
                                       color: lamp, strength: 0.34 + 0.08 * sin(t * 6)))
            }
            // His steps are painted: no hop and no rocking on the way. He breathes while he stands.
            var lean: Double = sin(beat) * 0.02 * (1 - stir)
            if walker.isDrunk { lean += sin(t * 1.3) * 0.14 }
            let breath: Double = 1 + sin(beat) * 0.015 * (1 - stir)
            let body: Double = high * breath
            var source = step.source
            if isTurned { source.z = -source.z }
            // Hung by the body's middle and the soles; turns around the feet.
            let aside: Double = (Double(step.source.z) / 2 - Double(step.middle)) * px * (isTurned ? -1 : 1)
            let below: Double = (Double(step.source.w) - Double(step.foot)) * px
            list.append(CitySprite(.picture, x: x + aside + sin(lean) * body / 2, y: y + below - leap - cos(lean) * body / 2, width: wide, height: body,
                                   color: SIMD3(repeating: light), strength: 1, angle: lean, source: source))
        }
    }

    private mutating func lights(_ lens: CityLens, _ t: Double, _ dt: Double, _ sky: CitySky, into list: inout [CitySprite]) {
        let z = lens.zoom
        func glow(_ x: Double, _ y: Double, _ radius: Double, _ color: SIMD3<Float>, _ strength: Double) {
            let (sx, sy, r) = (lens.x(x), lens.y(y), radius * z)
            guard strength > 0.02, lens.shows(sx, sy, margin: r) else { return }
            list.append(CitySprite(.glow, x: sx, y: sy, width: r * 2, height: r * 2, color: color, strength: strength))
        }
        for (index, fire) in CityMap.fires.enumerated() {
            let i = Double(index)
            let flicker: Double = sin(t * 7 + i * 2.1) * sin(t * 3.3 + i)
            glow(fire.x, fire.y, fire.z * 1.7, SIMD3(1, 0.55, 0.2), 0.27 + 0.1 * flicker)
        }
        for (index, light) in CityMap.hexLights.enumerated() {
            glow(light.x, light.y, light.z * 1.7, SIMD3(0.67, 0.31, 1), 0.3 + 0.12 * sin(t * 2.3 + Double(index)))
        }
        for (index, light) in CityMap.toxicLights.enumerated() {
            glow(light.x, light.y, light.z, SIMD3(0.43, 1, 0.24), 0.13 + 0.06 * sin(t * 1.4 + Double(index)) + Double(sky.hex) * 0.16)
        }
        // Things with a story glint now and then.
        for (index, spot) in CityMap.spots.enumerated() {
            let wave: Double = max(0, sin(t * 1.5 + Double(index) * 2.3))
            let glint: Double = pow(wave, 8)
            glow(Double(spot.point.x), Double(spot.point.y), 18 + 10 * glint, SIMD3(1, 0.84, 0.5), 0.7 * glint)
        }

        let wind = Double(sky.wind), heat = Double(sky.ember)
        for index in embers.indices {
            embers[index].age += embers[index].speed * dt
            if embers[index].age > 1 { embers[index].age = 0; embers[index].seed = .random(in: 0...9) }
            let ember = embers[index]
            let fire = CityMap.fires[ember.source]
            let isBig = fire.z > 60
            let spread: Double = sin(ember.seed * 5) * (isBig ? 14 : 4) + sin(t * 2 + ember.seed) * 6
            let rise: Double = ember.age * (isBig ? 120 : 46) * (0.7 + heat * 0.4)
            let x = lens.x(fire.x + spread + ember.age * 30 * wind), y = lens.y(fire.y - 8 - rise)
            guard lens.shows(x, y, margin: 4) else { continue }
            let side: Double = (isBig ? 3.8 : 2.6) * z
            list.append(CitySprite(.dot, x: x, y: y, width: side, height: side, color: SIMD3(1, 0.66, 0.27),
                                   strength: (1 - ember.age) * min(1, 0.35 + heat * 0.6)))
        }
        for index in smoke.indices {
            smoke[index].age += smoke[index].speed * dt
            if smoke[index].age > 1 { smoke[index].age = 0; smoke[index].seed = .random(in: 0...9) }
            let puff = smoke[index]
            let from = CityMap.chimneys[puff.source]
            let x = lens.x(from.x + puff.age * (20 + 90 * wind) + sin(puff.seed + puff.age * 4) * 8)
            let y = lens.y(from.y - puff.age * 110)
            let side: Double = (5 + puff.age * from.z) * z * 2
            guard lens.shows(x, y, margin: side) else { continue }
            let strength: Double = sin(min(1, puff.age * 1.2) * Double.pi) * 0.34
            list.append(CitySprite(.smoke, x: x, y: y, width: side, height: side, color: SIMD3(0.38, 0.37, 0.38), strength: strength))
        }
    }

    private mutating func air(_ lens: CityLens, _ t: Double, _ dt: Double, _ sky: CitySky, into list: inout [CitySprite]) {
        let z = lens.zoom
        let hex = Double(sky.hex), rain = Double(sky.rain), wind = Double(sky.wind)

        let wispColor: SIMD3<Float> = hex > 0.4 ? SIMD3(0.59, 1, 0.47) : SIMD3(1, 0.87, 0.55)
        for wisp in wisps {
            let strength: Double = (hex * 0.9 + (1 - rain) * 0.16) * max(0, sin(t * 1.3 + wisp.seed * 4))
            let x = lens.x(wisp.x + sin(t * 0.4 + wisp.seed) * 40), y = lens.y(wisp.y + sin(t * 0.6 + wisp.seed * 3) * 18)
            guard strength > 0.03, lens.shows(x, y, margin: 14 * z) else { continue }
            let side: Double = (hex > 0.4 ? 26 : 12) * z
            list.append(CitySprite(.glow, x: x, y: y, width: side, height: side, color: wispColor, strength: strength * 0.6))
            list.append(CitySprite(.dot, x: x, y: y, width: 3.4, height: 3.4, color: wispColor, strength: strength))
        }
        // The swamp by the tavern.
        for index in bubbles.indices {
            bubbles[index].age += bubbles[index].speed * dt
            if bubbles[index].age > 1 {
                let isLeft = Bool.random()
                bubbles[index].age = 0
                bubbles[index].x = isLeft ? .random(in: 1250...1310) : .random(in: 1360...1460)
                bubbles[index].y = isLeft ? .random(in: 450...495) : .random(in: 505...519)
            }
            let bubble = bubbles[index]
            let x = lens.x(bubble.x), y = lens.y(bubble.y)
            guard lens.shows(x, y, margin: 10) else { continue }
            list.append(CitySprite(.ring, x: x, y: y, width: 3 + bubble.age * 16 * z, height: 2 + bubble.age * 8 * z,
                                   color: SIMD3(0.7, 0.86, 0.47), strength: (1 - bubble.age) * 0.7))
        }

        for flock in flocks {
            for i in 0..<flock.count {
                let n = Double(i)
                let place: Double = n - Double(flock.count) / 2
                let x = lens.x(flock.x - abs(place) * 24 - n * 5)
                let y = lens.y(flock.y + place * 13 + sin(t * 0.8 + n) * 6)
                guard lens.shows(x, y, margin: 20) else { continue }
                list.append(CitySprite(.crow, x: x, y: y, width: 15 * z, height: 15 * z, color: SIMD3(0.03, 0.027, 0.04), strength: 1,
                                       flap: sin(t * 9 + n * 1.7 + flock.seed)))
            }
        }

        if rain > 0.02 { rainfall(lens, dt, rain, into: &list) }
        let sparks = Double(sky.ember) - 1
        if sparks > 0.02 || sky.ash > 0.3 { ashfall(lens, t, dt, sparks: sparks, ash: Double(sky.ash), wind: wind, into: &list) }
    }

    private mutating func rainfall(_ lens: CityLens, _ dt: Double, _ rain: Double, into list: inout [CitySprite]) {
        let tilt: Double = atan2(1, -0.2)
        for index in drops.indices {
            drops[index].y += drops[index].speed * dt / lens.height
            drops[index].x -= drops[index].speed * 0.2 * dt / lens.width
            if drops[index].y > 1 {
                drops[index].y = -0.04
                drops[index].x = .random(in: 0...1.4)
            }
            let drop = drops[index]
            list.append(CitySprite(.streak, x: drop.x * lens.width, y: drop.y * lens.height, width: drop.size * 1.3, height: 1.2,
                                   color: SIMD3(0.69, 0.77, 0.88), strength: 0.5 * rain, angle: tilt))
        }
        let reach = lens.width / lens.zoom / 2 + 10
        for index in splashes.indices {
            splashes[index].age += dt * splashes[index].speed
            if splashes[index].age > 1 {
                splashes[index].age = 0
                splashes[index].x = lens.center.x + .random(in: -reach...reach)
                splashes[index].y = .random(in: 380...580)
            }
            let splash = splashes[index]
            let x = lens.x(splash.x), y = lens.y(splash.y)
            guard lens.shows(x, y, margin: 6) else { continue }
            list.append(CitySprite(.ring, x: x, y: y, width: 3 + splash.age * 10, height: 1.6 + splash.age * 4.6,
                                   color: SIMD3(0.75, 0.82, 0.91), strength: 0.5 * rain * (1 - splash.age * 0.5)))
        }
    }

    /// Sparks go up on a blood moon, bone ash comes down.
    private mutating func ashfall(_ lens: CityLens, _ t: Double, _ dt: Double, sparks: Double, ash: Double, wind: Double,
                                  into list: inout [CitySprite]) {
        for index in flakes.indices {
            let way: Double = sparks > 0.02 ? -1.3 : 1
            flakes[index].y += flakes[index].speed * way * dt / lens.height
            flakes[index].x += (sin(t + flakes[index].seed) * 12 - 16 * wind) * dt / lens.width
            if flakes[index].y > 1 || flakes[index].y < 0 {
                flakes[index].y = way > 0 ? 0 : 1
                flakes[index].x = .random(in: 0...1)
            }
            if flakes[index].x < 0 { flakes[index].x = 1 }
            let flake = flakes[index]
            let x = flake.x * lens.width, y = flake.y * lens.height
            if sparks > 0.02 {
                guard index.isMultiple(of: 2) else { continue }
                let strength: Double = sparks * 1.3 * (0.4 + 0.5 * sin(t * 5 + flake.seed))
                list.append(CitySprite(.dot, x: x, y: y, width: flake.size * 1.6, height: flake.size * 1.6,
                                       color: SIMD3(1, 0.5, 0.16), strength: strength))
            } else {
                list.append(CitySprite(.flake, x: x, y: y, width: flake.size * 2.2, height: flake.size * 1.1,
                                       color: SIMD3(0.84, 0.82, 0.81), strength: 0.8 * ash, angle: t + flake.seed))
            }
        }
    }
}
