import SwiftUI

// MARK: - The thread as one line of time
//
// A conversation showed the letters and, on a tag in its header, how many times
// the two had fought ("3 – 0"), but not one of those fights (Art, 2026-12-31:
// "in the chat I do not see that we fought, nor how it ended"). Now a fight
// lies in the thread where it happened, between the letters, with its outcome;
// and the days are told as they were, where one "Today" hung over everything.

/// What stands in a conversation, top to bottom: a day's tag, a letter, a fight.
enum ThreadEntry: Identifiable {
    case day(String)
    case letter(DirectMessageItem)
    case fight(ThreadFight)

    var id: String {
        switch self {
        case .day(let name): "day-\(name)"
        case .letter(let letter): letter.id
        case .fight(let fight): "fight-\(fight.id)"
        }
    }
}

/// The dates of a thread: each read once, and the name of its day.
@MainActor
enum ThreadClock {
    /// The screen is laid out anew with every letter typed: a date is parsed once.
    private static var known: [String: Date] = [:]

    static func date(_ iso: String) -> Date? {
        if let date = known[iso] { return date }
        guard let date = ISODates.parse(iso) else { return nil }
        if known.count > 600 { known.removeAll(keepingCapacity: true) }
        known[iso] = date
        return date
    }

    private nonisolated static func format(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        // The screen speaks English ("Today"), so the month does too.
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter
    }

    private static let thisYear = format("MMM d")
    private static let anotherYear = format("MMM d, yyyy")

    /// "Today", "Yesterday", "Dec 29", "Dec 29, 2025".
    static func day(of date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return tr("Today", "Сегодня") }
        if calendar.isDateInYesterday(date) { return tr("Yesterday", "Вчера") }
        let isThisYear = calendar.component(.year, from: date) == calendar.component(.year, from: Date())
        return (isThisYear ? thisYear : anotherYear).string(from: date)
    }
}

extension GuildHallDetailView {
    /// Letters and fights in one line of time, a tag before each new day.
    ///
    /// The letters keep the order they came in (one still on its way is the last,
    /// whatever the phone's clock says); a fight goes before the first letter
    /// written after it.
    func threadEntries(_ vm: GuildHallViewModel) -> [ThreadEntry] {
        let now = Date()
        var fights = vm.threadFights.map { (at: ThreadClock.date($0.playedAt) ?? now, fight: $0) }[...]
        var line: [(at: Date, entry: ThreadEntry)] = []
        line.reserveCapacity(vm.activeThread.count + fights.count)

        for letter in vm.activeThread {
            let at = ThreadClock.date(letter.createdAt) ?? now
            while let next = fights.first, next.at <= at {
                line.append((at: next.at, entry: .fight(next.fight)))
                fights.removeFirst()
            }
            line.append((at: at, entry: .letter(letter)))
        }
        for rest in fights { line.append((at: rest.at, entry: .fight(rest.fight))) }

        var entries: [ThreadEntry] = []
        entries.reserveCapacity(line.count + 4)
        var told: Set<String> = []
        for item in line {
            let day = ThreadClock.day(of: item.at)
            // Once per day: a clock that runs behind must not hang the same tag twice.
            if told.insert(day).inserted { entries.append(.day(day)) }
            entries.append(item.entry)
        }
        return entries
    }

    // MARK: - A fight the two had

    /// A fight is nobody's letter: it lies across the thread on the forged well
    /// the arena's history is written on. The verdict with the cup or the broken
    /// shield, the reader's rating on a tag, who came at whom, the gold he took.
    func fightNote(_ fight: ThreadFight) -> some View {
        let ink = fightInk(fight)
        let gold = fight.gold ?? 0
        let when = formatMessageTime(fight.playedAt)

        return VStack(spacing: LayoutConstants.spaceXS) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(decorative: fightSeal(fight))
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                    Text(fightVerdict(fight))
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: LayoutConstants.spaceXS)
                    if fight.ratingChange != 0 {
                        ForgedTag(text: signedRating(fight.ratingChange), icon: "icon-pvp-rating", ink: ink)
                    }
                }

                HStack(alignment: .center, spacing: LayoutConstants.spaceSM) {
                    Text(fightStory(fight))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if gold > 0 {
                        HStack(spacing: LayoutConstants.space2XS) {
                            Text("+\(gold)")
                                .font(DarkFantasyTheme.numeral)
                                .foregroundStyle(DarkFantasyTheme.goldBright)
                                .monospacedDigit()
                            Image(decorative: "icon-gold")
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                        }
                        .lineLimit(1)
                        .fixedSize()
                    }
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .frame(maxWidth: .infinity, alignment: .leading)
            .forgedWell(tint: ink)

            Text(when)
                .font(DarkFantasyTheme.scrollTime)
                .foregroundStyle(DarkFantasyTheme.scrollTimeInk)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fightSpoken(fight, when: when))
    }

    func fightInk(_ fight: ThreadFight) -> Color {
        if fight.isWin { return DarkFantasyTheme.success }
        if fight.isLoss { return DarkFantasyTheme.textDanger }
        return DarkFantasyTheme.ladderPlace
    }

    /// The painted cup or broken shield, the arena history's own marks; crossed swords for a draw.
    func fightSeal(_ fight: ThreadFight) -> String {
        if fight.isWin { return "icon-wins" }
        if fight.isLoss { return "icon-losses" }
        return "icon-fights"
    }

    func fightVerdict(_ fight: ThreadFight) -> String {
        if fight.isWin { return tr("Victory", "Победа") }
        if fight.isLoss { return tr("Defeat", "Поражение") }
        return tr("Draw", "Ничья")
    }

    /// Who came at whom. The other one is the thread's own name, so he is not named again.
    func fightStory(_ fight: ThreadFight) -> String {
        switch fight.kind {
        case "revenge": fight.mine ? tr("You took revenge", "Ты взял реванш") : tr("Took revenge on you", "Взял у тебя реванш")
        case "challenge": tr("A duel by challenge", "Дуэль по вызову")
        case "friendly": tr("A friendly duel, nothing at stake", "Дружеская дуэль, на кону ничего")
        default: fight.mine ? tr("You attacked in the arena", "Ты напал на арене") : tr("Attacked you in the arena", "Напал на тебя на арене")
        }
    }

    /// +18, −12: with a real minus sign.
    func signedRating(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "−\(abs(value))"
    }

    func fightSpoken(_ fight: ThreadFight, when: String) -> String {
        var words = "\(fightVerdict(fight)). \(fightStory(fight)), \(when)."
        if fight.ratingChange != 0 { words += tr(" Rating \(signedRating(fight.ratingChange)).", " Рейтинг \(signedRating(fight.ratingChange)).") }
        if let gold = fight.gold, gold > 0 { words += " \(gold) gold." }
        return words
    }
}
