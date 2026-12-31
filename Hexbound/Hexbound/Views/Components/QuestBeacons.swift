import SwiftUI

// MARK: - Where the quests are

/// One place where the quest book sends the hero, with everything he has to do there. The open
/// world and the city both show it as a bubble at the edge of the screen (Art, 2026-12-31:
/// "every quest of the journal marked with such bubbles, so that it is clear where and what").
struct QuestGoal: Identifiable, Equatable {
    struct Job: Equatable {
        let title: String
        let task: String
        var have = 0
        var need = 1
    }

    let place: LorePlace
    /// The place's name under the bubble.
    let name: String
    /// The story or an errand, not only the day's jobs: the bubble wears the quest's wax.
    var isStory: Bool
    var jobs: [Job]

    var id: String { Self.id(of: place) }

    /// "The Arena 1/3": how far the first job is, when it is more than one step.
    var caption: String { progress.map { "\(name) \($0)" } ?? name }

    /// "1/3"; nil when there is nothing to count.
    var progress: String? {
        guard let job = jobs.first, job.need > 1 else { return nil }
        return "\(min(job.have, job.need))/\(job.need)"
    }

    /// How wide the caption is drawn: the bubbles keep clear of each other's words.
    var captionWidth: CGFloat {
        let font = UIFont(name: "Oswald-Regular", size: DarkFantasyTheme.worldPinLineSize)
            ?? .systemFont(ofSize: DarkFantasyTheme.worldPinLineSize)
        return (caption as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }

    static func id(of place: LorePlace) -> String {
        switch place {
        case .spot(let name): "spot-" + name
        case .dungeon(let id): "dungeon-" + id
        case .building(let id): "building-" + id
        case .page(let id): "page-" + id
        case .dragon: "dragon"
        }
    }

    /// Inside the wall; the rest lies out in the open world.
    var building: String? {
        if case .building(let id) = place { return id }
        return nil
    }

    // MARK: Reading the book

    /// The story first, then the errand, then the day's jobs; two jobs at one place are one goal.
    /// A job done anywhere (a potion drunk, a blade sharpened) has no place and no bubble.
    @MainActor
    static func all(hero: Character?, day: [Quest], nextDungeon: String?, language: GameLanguage) -> [QuestGoal] {
        // The player turned the marks off: Settings → Game.
        guard let hero, SettingsManager.shared.marksQuests else { return [] }
        var goals: [QuestGoal] = []

        func add(_ place: LorePlace, _ name: String, _ job: Job, isStory: Bool) {
            if case .building(let id) = place, !BuildingUnlockConfig.isUnlocked(id, characterLevel: hero.level) { return }
            if let at = goals.firstIndex(where: { $0.place == place }) {
                goals[at].jobs.append(job)
                goals[at].isStory = goals[at].isStory || isStory
            } else {
                goals.append(QuestGoal(place: place, name: name, isStory: isStory, jobs: [job]))
            }
        }

        if let story = StoryStore.shared.story(of: hero), let now = story.current, let page = QuestPage.of(now.id) {
            if now.open {
                // Two places share one count: "0/2" under each would say two goes at each.
                let isOneWay = page.ways.count == 1
                let job = Job(title: page.title(language), task: page.task(language),
                              have: isOneWay ? now.have : 0, need: isOneWay ? now.need : 1)
                for way in page.ways where !isBehind(way.place, story: story) {
                    add(way.place, way.name(language), job, isStory: true)
                }
            } else {
                let job = Job(title: page.title(language),
                              task: language("Reach level \(now.level) first", "Сначала дойди до уровня \(now.level)"))
                add(QuestPage.levels.place, QuestPage.levels.name(language), job, isStory: true)
            }
        }

        if let building = FaceDoorStore.shared.signedBuilding(for: hero) {
            let way = building == "tavern" ? QuestPage.tavern : QuestPage.descent
            let isJawWhole = FaceDoorStore.shared.stage(of: hero) == .jawWhole
            add(way.place, way.name(language), Job(
                title: language("The Door with a Face", "Дверь с лицом"),
                task: isJawWhole ? language("Put the jaw into the door", "Вставить челюсть в дверь")
                    : language("Speak to Gretta in the tavern", "Поговорить с Греттой в таверне")), isStory: true)
        }

        for quest in day where !quest.rewardClaimed && !quest.canClaim {
            guard let (place, name) = place(of: quest, nextDungeon: nextDungeon, language: language) else { continue }
            add(place, name, Job(title: quest.dayName(language), task: quest.dayTask(language),
                                 have: quest.progress, need: quest.target), isStory: false)
        }
        return goals
    }

    /// Two ways lead out of "The Quota": what the hero has heard tells which is walked already.
    private static func isBehind(_ place: LorePlace, story: StoryProgress) -> Bool {
        guard story.current?.id == "the_quota" else { return false }
        switch place {
        case .building("ranks"): return story.heard.contains("names")
        case .building("battlepass"): return story.heard.contains("herald") && story.heard.contains("season")
        default: return false
        }
    }

    private static func place(of quest: Quest, nextDungeon: String?, language: GameLanguage) -> (LorePlace, String)? {
        switch quest.type {
        case "pvp_wins": return (.building("arena"), language("The Arena", "Арена"))
        case "gold_spent": return (.building("shop"), language("Snirk's Shop", "Лавка Шнырка"))
        case "gold_mine_collect": return (.building("gold-mine"), language("The Mine", "Шахта"))
        case "dungeons_complete":
            guard let nextDungeon else { return nil }
            return (.dungeon(nextDungeon), WorldMap.place(for: nextDungeon)?.name ?? language("The Dungeon", "Подземелье"))
        default: return nil
        }
    }
}

extension AppState {
    /// What has to be done at a place, on the ribbon: a tap on its bubble says it.
    func tellJobs(of goal: QuestGoal) {
        guard let job = goal.jobs.first else { return }
        let more = goal.jobs.dropFirst().map(\.title)
        showToast(job.title, subtitle: ([job.task] + more).joined(separator: " · "), type: .info)
    }
}

// MARK: - Where the bubbles stand

/// A goal as the camera sees it.
struct BeaconTarget: Equatable {
    let id: String
    /// Units of the map the camera is over.
    let point: CGPoint
    /// Of the words under its bubble.
    let captionWidth: CGFloat
}

struct Beacon: Equatable, Identifiable {
    let id: String
    var position: CGPoint
    /// Which way the tip looks, clockwise from the top.
    var angle: Double
    /// The words stand towards the middle of the screen.
    var isOnLeft: Bool
}

enum BeaconLayout {
    /// More would be a fence round the map.
    static let limit = 6

    /// Puts a bubble on the edge of `area` for every target out of sight. The first ones have
    /// the best places, the rest slide along the edge until they are clear. `targets` in the
    /// screen's points. `sight`: where a place is seen, and
    /// wears its own bubble (`QuestMarks`).
    static func place(_ targets: [BeaconTarget], in area: CGRect, sight: CGRect) -> [Beacon] {
        guard area.width > 0, area.height > 0 else { return [] }
        var placed: [Beacon] = []
        var taken: [CGRect] = []
        for target in targets where placed.count < limit {
            if sight.contains(target.point) { continue }
            guard let spot = free(near: mark(of: target.point, on: area), on: area, width: target.captionWidth, taken: taken) else { continue }
            let turn = atan2(Double(target.point.x - spot.x), Double(spot.y - target.point.y))
            placed.append(Beacon(id: target.id, position: CGPoint(x: spot.x.rounded(), y: spot.y.rounded()),
                                 angle: (turn * 60).rounded() / 60, isOnLeft: spot.x < area.midX))
            taken.append(room(at: spot, on: area, width: target.captionWidth))
        }
        return placed
    }

    /// A bubble with its tip, and the words under it (`BeaconBubble`'s own offsets).
    private static func room(at point: CGPoint, on area: CGRect, width: CGFloat) -> CGRect {
        let bubble = CGRect(x: point.x - 32, y: point.y - 32, width: 64, height: 78)
        let start = point.x < area.midX ? point.x - 24 : point.x + 24 - width
        return bubble.union(CGRect(x: start - 6, y: point.y + 20, width: width + 12, height: 26))
    }

    /// The nearest place along the edge where nothing stands yet.
    private static func free(near mark: CGFloat, on area: CGRect, width: CGFloat, taken: [CGRect]) -> CGPoint? {
        let step: CGFloat = 6
        let whole = 2 * (area.width + area.height)
        var away: CGFloat = 0
        while away <= whole / 2 {
            for side in [away, -away] {
                let point = point(at: mark + side, on: area)
                let room = room(at: point, on: area, width: width)
                if !taken.contains(where: room.intersects) { return point }
            }
            away += step
        }
        return nil
    }

    /// Where the ray from the middle to `point` crosses the edge, as a way along it from the
    /// top left corner, clockwise.
    private static func mark(of point: CGPoint, on area: CGRect) -> CGFloat {
        let dx = point.x - area.midX, dy = point.y - area.midY
        let scale = min(area.width / 2 / max(abs(dx), 0.01), area.height / 2 / max(abs(dy), 0.01))
        let x = min(max(area.width / 2 + dx * scale, 0), area.width)
        let y = min(max(area.height / 2 + dy * scale, 0), area.height)
        if y <= 0.5 { return x }
        if x >= area.width - 0.5 { return area.width + y }
        if y >= area.height - 0.5 { return area.width + area.height + (area.width - x) }
        return 2 * area.width + area.height + (area.height - y)
    }

    private static func point(at mark: CGFloat, on area: CGRect) -> CGPoint {
        let whole = 2 * (area.width + area.height)
        var way = mark.truncatingRemainder(dividingBy: whole)
        if way < 0 { way += whole }
        if way <= area.width { return CGPoint(x: area.minX + way, y: area.minY) }
        way -= area.width
        if way <= area.height { return CGPoint(x: area.maxX, y: area.minY + way) }
        way -= area.height
        if way <= area.width { return CGPoint(x: area.maxX - way, y: area.maxY) }
        way -= area.width
        return CGPoint(x: area.minX, y: area.maxY - way)
    }
}

// MARK: - The bubble

/// The round window with its gold tip: at the screen's edge and on the place itself alike.
private struct BeaconFace: View {
    let goal: QuestGoal
    var boss: BossInfo?
    /// Which way the tip looks, clockwise from the top.
    let angle: Double
    /// The side the wax sits on: 1 right, -1 left.
    let waxSide: CGFloat

    var body: some View {
        ZStack {
            BeaconTip()
                .fill(DarkFantasyTheme.gold)
                .overlay(BeaconTip().stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
                .frame(width: 20, height: 13)
                .offset(y: -25)
                .rotationEffect(.radians(angle))
            BeaconPicture(goal: goal, boss: boss)
                .frame(width: 34, height: 34)
                .clipShape(Circle())
            Circle()
                .strokeBorder(DarkFantasyTheme.gold, lineWidth: 2.5)
                .frame(width: 38, height: 38)
        }
        .background(Circle().fill(DarkFantasyTheme.worldDock).frame(width: 36, height: 36))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 2)
        .overlay {
            if goal.isStory { QuestSeal(side: 22).offset(x: 17 * waxSide, y: -15) }
        }
        .frame(width: 60, height: 60)
    }
}

private struct BeaconWords: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(DarkFantasyTheme.worldPinLine)
            .foregroundStyle(DarkFantasyTheme.worldInk)
            .lineLimit(1)
            .fixedSize()
            // Read over snow, lava and water alike.
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
    }
}

/// At the edge of the screen: who or what waits there, which way it is, and its name.
struct BeaconBubble: View {
    let goal: QuestGoal
    let beacon: Beacon
    /// The next boss's face, where the map knows him.
    var boss: BossInfo?
    let action: () -> Void

    private var isOnLeft: Bool { beacon.isOnLeft }

    var body: some View {
        Button(action: action) {
            BeaconFace(goal: goal, boss: boss, angle: beacon.angle, waxSide: isOnLeft ? 1 : -1)
                .overlay(alignment: isOnLeft ? .bottomLeading : .bottomTrailing) {
                    Text(goal.caption)
                        .modifier(BeaconWords())
                        .offset(x: isOnLeft ? 6 : -6, y: 14)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((["Show " + goal.caption] + goal.jobs.map(\.task)).joined(separator: ". "))
        .position(beacon.position)
    }
}

/// The same bubbles on the place itself, once it is in sight (Art, 2026-12-31: "the mark must
/// stay on the quest's object when it comes into view; it vanishes and there is nothing to tap").
/// They stand on the ground of the map and move with it. The place has its name already: only
/// the progress is written. Two and more: lands seen through one gate.
struct QuestMarks: View {
    let goals: [QuestGoal]
    /// Those whose bubble stands at the screen's edge now.
    let away: Set<String>
    var boss: (QuestGoal) -> BossInfo? = { _ in nil }
    /// Under the thing it marks, the tip up; otherwise over it.
    var isUnder = false
    let onPick: (QuestGoal) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDown = false

    /// From the middle of a bubble to the end of its tip.
    static let reach: CGFloat = 34

    var body: some View {
        // Room for the numbers beside each.
        HStack(spacing: goals.count > 1 && goals.contains { $0.progress != nil } ? 32 : 0) {
            ForEach(goals.filter { !away.contains($0.id) }) { goal in
                Button { onPick(goal) } label: {
                    BeaconFace(goal: goal, boss: boss(goal), angle: isUnder ? 0 : .pi, waxSide: -1)
                        .overlay {
                            if let progress = goal.progress {
                                Text(progress)
                                    .modifier(BeaconWords())
                                    .frame(width: 60, alignment: .leading)
                                    .offset(x: 54)
                                    .allowsHitTesting(false)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(([goal.caption] + goal.jobs.map(\.task)).joined(separator: ". "))
            }
        }
        .fixedSize()
        .offset(y: isDown ? 3 : -3)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.75).repeatForever(autoreverses: true), value: isDown)
        .onAppear { isDown = true }
    }
}

/// Who or what waits there, for a round window.
private struct BeaconPicture: View {
    let goal: QuestGoal
    var boss: BossInfo?

    var body: some View {
        if let boss {
            BossArtImage(boss: boss, kind: .portrait, style: .lit, contentMode: .fill)
        } else {
            switch goal.place {
            case .building(let id):
                if let building = cityBuildings.first(where: { $0.id == id }) { art(building.imageName) }
            case .spot(let name):
                if let spot = WorldMap.spots.first(where: { $0.name == name }) { art(spot.iconAsset) }
            case .dungeon(let id):
                if let hall = WorldMap.windowAsset(for: id) {
                    Image(decorative: hall).resizable().interpolation(.high).scaledToFill()
                }
            case .dragon:
                Image(decorative: "world-dragon-face").resizable().interpolation(.high).scaledToFill()
            case .page:
                EmptyView()
            }
        }
    }

    private func art(_ name: String) -> some View {
        Image(decorative: name).resizable().interpolation(.high).scaledToFit()
    }
}

// MARK: - On the map of the whole world

/// A land's quests: from so far there is no telling one place from another, so they stand
/// together, and a tap goes straight there. Adventures has them in a row under its plate, the
/// city at both hands of the hero, on its own walls: under its plate hang other lands' names.
struct AtlasQuests: View {
    let goals: [QuestGoal]
    let isCity: Bool
    let onPick: (QuestGoal) -> Void

    /// More would run under the circles on the smallest phone.
    static let limit = 5
    static let cityLimit = 4
    static let side = LayoutConstants.touchMin
    /// The hero's figure stands between the two columns.
    private static let heroGap: CGFloat = 44

    /// How tall the city's rows are.
    static func cityHeight(_ count: Int) -> CGFloat { CGFloat((min(count, cityLimit) + 1) / 2) * side }

    var body: some View {
        if isCity {
            VStack(spacing: 0) {
                if goals.count > 2 { pair(from: 2) }
                pair(from: 0)
            }
        } else {
            HStack(spacing: 0) {
                ForEach(goals.prefix(Self.limit)) { mark($0) }
            }
        }
    }

    private func pair(from first: Int) -> some View {
        HStack(spacing: Self.heroGap) {
            ForEach(first..<first + 2, id: \.self) { index in
                if goals.indices.contains(index) {
                    mark(goals[index])
                } else {
                    Color.clear
                        .frame(width: Self.side, height: Self.side)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func mark(_ goal: QuestGoal) -> some View {
        Button { onPick(goal) } label: {
            BeaconPicture(goal: goal)
                .frame(width: 32, height: 32)
                .clipShape(Circle())
                .background(Circle().fill(DarkFantasyTheme.worldDock).frame(width: 34, height: 34))
                .overlay(Circle().strokeBorder(DarkFantasyTheme.gold, lineWidth: 2.5).frame(width: 36, height: 36))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 2)
                .overlay(alignment: .topTrailing) {
                    if goal.isStory { QuestSeal(side: 20).offset(x: 7, y: -7) }
                }
                .frame(width: Self.side, height: Self.side)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(([goal.caption] + goal.jobs.map(\.task)).joined(separator: ". "))
    }
}

private struct BeaconTip: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
