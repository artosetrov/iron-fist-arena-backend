import SwiftUI

// MARK: - Merchant Tip Model

/// A single merchant tip with styled text segments.
struct MerchantTip: Equatable, Hashable {
    /// `**marked**` words are gold. The voice is filed under the English without its marks.
    let en: String
    let ru: String

    init(_ en: String, _ ru: String) {
        self.en = en
        self.ru = ru
    }

    var spoken: String { en.replacingOccurrences(of: "**", with: "") }

    /// Build an AttributedString for display. A marked word keeps the size of the
    /// line it stands in: with a font of its own it was half as tall.
    @MainActor
    func attributedText(in language: GameLanguage) -> AttributedString {
        var result = AttributedString()
        for (index, piece) in language(en, ru).components(separatedBy: "**").enumerated() {
            var part = AttributedString(piece)
            if index.isMultiple(of: 2) {
                part.foregroundColor = DarkFantasyTheme.npcSpeechText
            } else {
                part.foregroundColor = DarkFantasyTheme.goldBright
                part.inlinePresentationIntent = .stronglyEmphasized
            }
            result.append(part)
        }
        return result
    }
}

// MARK: - Merchant Tip Provider

/// Provides contextual merchant tips based on the current shop tab.
/// Tips are client-side only — no backend model exists for merchant content.
@MainActor @Observable
final class MerchantTipProvider {
    private(set) var currentTip: MerchantTip
    /// Which of the tab's tips is showing, for the rivets on the speech frame;
    /// nil while an out-of-cycle line (not enough gold) is up.
    private(set) var tipPosition: (index: Int, count: Int)? = nil
    private var currentTabIndex: Int = 0
    private var currentTipIndex: Int = 0

    init() {
        currentTip = Self.tipsByTab[0]?.first ?? Self.gearQuestTip
        updateCurrentTip(animated: false)
    }

    /// "Warrior's Gear" is open: the merchant leads with it (prototype,
    /// QA 2026-12-16) on the All and Equipment tabs.
    private var gearQuestOpen: Bool {
        TutorialManager.shared.tutorialQuests.contains { $0.questId == "equip_gear" && !$0.isCompleted }
    }

    private static let gearQuestTip = MerchantTip("You need **any armour**. Choose a piece and tap **BUY & EQUIP**.",
        "Тебе нужна **любая броня**. Выбери и жми **BUY & EQUIP**.")

    // MARK: - Tab Change

    func updateTab(_ tabIndex: Int) {
        currentTabIndex = tabIndex
        currentTipIndex = 0
        updateCurrentTip(animated: true)
    }

    // MARK: - Cycle to Next Tip

    func nextTip() {
        currentTipIndex += 1
        updateCurrentTip(animated: true)
    }

    // MARK: - Insufficient Funds Override

    // MARK: - Private

    private func updateCurrentTip(animated: Bool) {
        var tips = Self.tipsByTab[currentTabIndex] ?? Self.tipsByTab[0] ?? []
        if gearQuestOpen, currentTabIndex == 0 || currentTabIndex == 2 {
            tips.insert(Self.gearQuestTip, at: 0)
        }
        guard !tips.isEmpty else { return }
        let index = currentTipIndex % tips.count
        tipPosition = (index, tips.count)
        if animated {
            withAnimation(.easeOut(duration: MotionConstants.instant)) {
                currentTip = tips[index]
            }
        } else {
            currentTip = tips[index]
        }
    }

    // MARK: - Tips Content

    /// Tab index → tips. Matches ShopViewModel.tabs: [All, Weapons, Equipment, Potions]
    /// Content is flavor text + navigation nudges only — no balance data or formulas.
    private static let tipsByTab: [Int: [MerchantTip]] = [
        // All tab
        0: [
            MerchantTip("Tap a thing. I will show you **what it adds** before you pay.",
                        "Нажми на вещь. Покажу, **что она даст**, ещё до оплаты."),
            MerchantTip("Short of **gems**? Tap **GET MORE** above.",
                        "Не хватает **самоцветов**? Жми **GET MORE** наверху."),
            MerchantTip("Fill the empty places first: **any armour** is better than skin.",
                        "Сначала закрой пустые места: **любая броня** лучше кожи."),
            MerchantTip("Take some **potions** with you. The previous owner did not.",
                        "Возьми с собой **зелья**. Прежний хозяин не взял."),
        ],
        // Weapons tab
        1: [
            MerchantTip("A **good blade**. It has only been used on other people.",
                        "**Хороший клинок**. Проверен на других."),
            MerchantTip("Look for the mark of **your class**. The rest will not sit in your hand.",
                        "Ищи знак **своего ремесла**. Остальное тебе не по руке."),
            MerchantTip("**Legendary** ones hit hardest. They also cost the most. I am not ashamed.",
                        "**Легендарное** бьёт сильнее всего. И стоит дороже всего. Мне не стыдно."),
        ],
        // Gear tab
        2: [
            MerchantTip("Good armour saves lives. Start with the **chest**: that is where you are biggest.",
                        "Броня спасает жизнь. Начни с **нагрудника**: туда проще всего попасть."),
            MerchantTip("Do not forget **boots**. Barefoot, you will not get far.",
                        "Не забудь **сапоги**. Босиком далеко не уйдёшь."),
            MerchantTip("Some armour is made for **one class**. Look at the mark before you pay.",
                        "Бывает броня для **одного ремесла**. Смотри на знак, прежде чем платить."),
        ],
        // Potions tab
        3: [
            MerchantTip("Buy **health potions** before you go down. There is no shop down there.",
                        "Купи **зелья здоровья** до спуска. Внизу лавки нет."),
            MerchantTip("**Stamina** in a vial: two a day, no more. The third comes back up.",
                        "**Выносливость** в склянке: две в день, не больше. Третья выйдет обратно."),
            MerchantTip("Whose blood is in the **vials**? Fresh. That is all you need to know.",
                        "Чья кровь в **склянках**? Свежая. Больше тебе знать не надо."),
        ],
    ]
}
