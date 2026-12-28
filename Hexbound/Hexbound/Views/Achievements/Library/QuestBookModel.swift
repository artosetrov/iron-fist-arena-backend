import SwiftUI

// MARK: - The quest book in hand

/// The book that lies on the Library's table: which sheet is open, what is being written on
/// it, which title card stands over it. The moves are timed here and drawn by `QuestBookView`,
/// as `LoreLibraryModel` does it for the shelves.
@MainActor @Observable
final class QuestBookModel {
    enum Sheet: Hashable {
        case contents
        /// The day's quests and their chest.
        case today
        case quest(String)
        /// Gretta's errand, the door with a face.
        case door
        case finds
        /// The next act, under wax.
        case seal
    }

    private(set) var story: StoryProgress?
    /// The day's quests are in the book. With the story still shut they are all there is in it.
    var hasToday = false
    var isThere: Bool { story != nil || hasToday }
    private(set) var door: FaceDoorQuest.Stage?
    private(set) var level = 1
    private var read = StoryRead(heroId: "")
    /// `StoryRead` lives in the defaults, which nobody observes: a change counts here.
    private var marks = 0

    /// Off the table.
    private(set) var isTaken = false
    /// 0 on the table, 1 before the eyes.
    private(set) var flight: CGFloat = 0
    private(set) var coverAngle: Double = 0
    private(set) var coverOpacity: Double = 1
    /// The pages can be read and touched.
    private(set) var isOpen = false
    private(set) var isMoving = false
    private(set) var sheet: Sheet = .contents
    /// The sheet flying off, and how far it is.
    private(set) var leaving: Sheet?
    private(set) var leavingBy: CGFloat = 0
    /// Its ink is still wet: the lines come one after another.
    private(set) var fresh: Sheet?
    /// The quest whose outcome is being written; the wax falls after it.
    private(set) var writing: String?
    private(set) var card: QuestAct?
    /// The end of act I, over the well: how many of its lines are said.
    private(set) var turnLines: Int?
    /// The thing on the table whose line is being told.
    var told: QuestThing?
    /// The sheet follows a finger: whatever lies under it is not pressed.
    var isHeld = false
    var isStill = false
    private var afterCard: (() -> Void)?

    // MARK: What is in it

    func take(story: StoryProgress?, door: FaceDoorQuest.Stage?, hero: Character?) {
        let isNewHero = read.heroId != (hero?.id ?? "")
        read = StoryRead(heroId: hero?.id ?? "")
        level = hero?.level ?? 1
        self.door = door
        self.story = story
        guard let story, hero != nil else {
            if !sheets.contains(sheet) { sheet = here }
            return
        }
        read.begin(story)
        if isNewHero || !sheets.contains(sheet) { sheet = here }
        marks += 1
    }

    var sheets: [Sheet] {
        guard let story else { return hasToday ? [.today] : [.contents] }
        var all: [Sheet] = [.contents] + (hasToday ? [.today] : []) + storySheets
        if hasDoor { all.append(.door) }
        return story.done.isEmpty ? all : all + [.finds]
    }

    private var storySheets: [Sheet] {
        guard let story else { return [] }
        return story.done.filter { QuestPage.of($0) != nil }.map(Sheet.quest) + [story.current.map { Sheet.quest($0.id) } ?? .seal]
    }

    var hasDoor: Bool { door != nil && door != .locked }
    var isDoorOpen: Bool { door == .open }

    func isDone(_ id: String) -> Bool { story?.done.contains(id) == true }

    /// Where the book opens: the first outcome not yet written, or the quest to do now.
    private var here: Sheet {
        guard let story else { return hasToday ? .today : .contents }
        if let id = story.done.first(where: { read.isNew(end: $0) && QuestPage.of($0) != nil }) { return .quest(id) }
        // Put down before the ribbon was turned: the end of the act is still to come.
        if story.current == nil, read.isNew(card: 2), let last = story.done.last { return .quest(last) }
        return storySheets.last ?? .contents
    }

    /// The quest to do now, or the wax over the next act.
    var now: Sheet { storySheets.last ?? .contents }

    func isNew(_ sheet: Sheet) -> Bool {
        _ = marks
        return switch sheet {
        case .quest(let id): read.isNew(sheet: id) || (isDone(id) && read.isNew(end: id))
        case .door: read.isNew(sheet: "door")
        case .contents, .today, .finds, .seal: false
        }
    }

    /// Sheets with something the hero has not read: the number on the bookmark.
    var news: Int { sheets.filter(isNew).count }

    // MARK: Taking it and putting it back

    /// At the day's quests when asked, otherwise where the story is.
    func open(atToday: Bool = false) {
        guard !isTaken, isThere else { return }
        sheet = atToday && hasToday ? .today : here
        if let story, sheet != .today {
            let act = self.act(of: sheet)
            if act <= story.current?.act ?? 1, read.isNew(card: act) {
                return show(card: act) { self.open() }
            }
        }
        isTaken = true
        told = nil
        SFXManager.shared.play(.clothRustle)
        guard !isStill else {
            (flight, coverAngle, coverOpacity, isOpen) = (1, 90, 0, true)
            return arrive()
        }
        isMoving = true
        Task {
            // The frame it lies in has to be drawn before it can leave it.
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.48)) { flight = 1 }
            try? await Task.sleep(for: .milliseconds(620))
            isOpen = true
            SFXManager.shared.play(.scrollUnfurl, level: 0.6)
            arrive()
            withAnimation(.easeIn(duration: 0.46)) { coverAngle = -90 }
            try? await Task.sleep(for: .milliseconds(460))
            coverOpacity = 0
            isMoving = false
        }
    }

    func close() {
        guard isTaken, !isMoving else { return }
        SFXManager.shared.play(.clothRustle)
        writing = nil
        fresh = nil
        isOpen = false
        coverAngle = 0
        guard !isStill else {
            (flight, coverOpacity, isTaken) = (0, 1, false)
            return
        }
        isMoving = true
        coverOpacity = 1
        withAnimation(.easeIn(duration: 0.38)) { flight = 0 }
        Task {
            try? await Task.sleep(for: .milliseconds(390))
            isTaken = false
            isMoving = false
        }
    }

    // MARK: Turning the sheets

    func neighbour(forward: Bool) -> Sheet? {
        guard let at = sheets.firstIndex(of: sheet) else { return nil }
        let next = at + (forward ? 1 : -1)
        return sheets.indices.contains(next) ? sheets[next] : nil
    }

    /// `from`: how far a finger has carried the sheet already.
    func turn(to next: Sheet, from: CGFloat = 0, width: CGFloat = 430) {
        guard isOpen, !isMoving, next != sheet, let there = sheets.firstIndex(of: next) else { return }
        let isForward = from == 0 ? there > (sheets.firstIndex(of: sheet) ?? 0) : from < 0
        writing = nil
        SFXManager.shared.play(.scrollUnfurl, level: 0.5)
        guard !isStill else {
            sheet = next
            return arrive()
        }
        isMoving = true
        leaving = sheet
        leavingBy = from
        sheet = next
        arrive()
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.easeIn(duration: 0.28)) { leavingBy = (isForward ? -1.15 : 1.15) * width }
            try? await Task.sleep(for: .milliseconds(290))
            leaving = nil
            leavingBy = 0
            isMoving = false
        }
    }

    /// The ribbon under a finished quest.
    func turnOver() {
        let story = storySheets
        guard let at = story.firstIndex(of: sheet), at + 1 < story.count else { return }
        let next = story[at + 1]
        if next == .seal, read.isNew(card: 2) { return playTurn() }
        let act = self.act(of: next)
        if act != self.act(of: sheet), read.isNew(card: act) {
            show(card: act) { self.turn(to: next) }
        } else {
            turn(to: next)
        }
    }

    /// The reader has come to a sheet: the ink dries, a finished quest gets its outcome.
    private func arrive() {
        fresh = nil
        switch sheet {
        case .quest(let id):
            if isDone(id), read.isNew(end: id) {
                if isStill { read.write(end: id) } else { writing = id }
                SFXManager.shared.play(.quillScratch)
            } else if read.isNew(sheet: id) {
                fresh = sheet
                SFXManager.shared.play(.quillScratch, level: 0.7)
            }
            read.open(sheet: id)
        case .door:
            if read.isNew(sheet: "door") {
                fresh = sheet
                SFXManager.shared.play(.quillScratch, level: 0.7)
            }
            read.open(sheet: "door")
        case .contents, .today, .finds, .seal: break
        }
        marks += 1
    }

    /// The last word is written: the wax falls on it.
    func seal(_ id: String) {
        guard writing == id else { return }
        read.write(end: id)
        marks += 1
        withAnimation(.easeIn(duration: 0.3)) { writing = nil }
        Task {
            try? await Task.sleep(for: .milliseconds(280))
            SFXManager.shared.play(.waxStamp)
            HapticManager.medium()
        }
    }

    // MARK: The title cards

    private func act(of sheet: Sheet) -> Int {
        switch sheet {
        case .quest(let id): QuestPage.of(id)?.act ?? 0
        case .seal: 2
        case .contents, .today, .door, .finds: story?.current?.act ?? 2
        }
    }

    func show(card act: Int, then: (() -> Void)? = nil) {
        read.show(card: act)
        marks += 1
        afterCard = then
        SFXManager.shared.play(.bossSealHit, level: 0.8)
        HapticManager.heavy()
        withAnimation(.easeOut(duration: MotionConstants.reward)) { card = QuestAct.of(act) }
    }

    func dismissCard() {
        guard card != nil else { return }
        let then = afterCard
        afterCard = nil
        withAnimation(.easeOut(duration: MotionConstants.reward)) { card = nil }
        then?()
    }

    /// The end of act I: the page lies on the counter over the well, and somebody answers.
    private func playTurn() {
        withAnimation(.easeOut(duration: MotionConstants.reward)) { turnLines = 0 }
        Task {
            for line in 1...QuestAct.turn.count {
                try? await Task.sleep(for: .milliseconds(line == 1 ? 700 : 2400))
                withAnimation(.easeOut(duration: 0.9)) { turnLines = line }
            }
            try? await Task.sleep(for: .milliseconds(3200))
            show(card: 2) { self.turn(to: .seal) }
            try? await Task.sleep(for: .milliseconds(700))
            turnLines = nil
        }
    }
}
