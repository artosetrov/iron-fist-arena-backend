import SwiftUI

// MARK: - The menu of the whole Book
//
// 2026-12-27, Art: a menu over all the volumes, by theme and by bookmark, behind the one
// button of a page. The contents of any volume open under a small shelf of all eight; the
// second leaf holds the pages the reader marked. Prototype: the canvas "Hexbound: библиотека".

/// The pages the reader marked, and the page he read last. Kept on the device.
enum LoreMarks {
    private static let key = "lore.marks"
    private static let lastKey = "lore.last"

    static var all: [LoreLibraryModel.Page] {
        (UserDefaults.standard.stringArray(forKey: key) ?? []).compactMap(page(from:))
    }

    static func keep(_ marks: [LoreLibraryModel.Page]) {
        UserDefaults.standard.set(marks.compactMap(word(for:)), forKey: key)
    }

    static var last: LoreLibraryModel.Page? {
        get { UserDefaults.standard.string(forKey: lastKey).flatMap(page(from:)) }
        set { UserDefaults.standard.set(newValue.flatMap(word(for:)), forKey: lastKey) }
    }

    private static func word(for page: LoreLibraryModel.Page) -> String? {
        switch page {
        case .entry(let id): "entry/" + id
        case .thing(let id): "thing/" + id
        case .deeds: "page/deeds"
        case .contents, .scrolls: nil
        }
    }

    private static func page(from word: String) -> LoreLibraryModel.Page? {
        let parts = word.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        switch parts[0] {
        case "entry": return .entry(parts[1])
        case "thing": return .thing(parts[1])
        case "page": return parts[1] == "deeds" ? .deeds : nil
        default: return nil
        }
    }
}

struct LoreBookMenu: View {
    let model: LoreLibraryModel
    let volume: LoreVolume

    private var language: GameLanguage { model.language }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                tab(.volumes, language("Volumes", "Тома"), count: nil)
                tab(.marks, language("Bookmarks", "Закладки"), count: model.markedPages.count)
            }
            switch model.tab {
            case .volumes:
                LoreSmallShelf(model: model, chosen: volume)
                if volume.isThings {
                    LoreThingsContentsPage(model: model).id("contents-things")
                } else {
                    LoreContentsPage(model: model, volume: volume).id("contents-\(volume.id)")
                }
            case .marks:
                LoreMarksPage(model: model)
            }
        }
    }

    private func tab(_ tab: LoreLibraryModel.Tab, _ word: String, count: Int?) -> some View {
        let isChosen = model.tab == tab
        return Button {
            HapticManager.light()
            model.show(tab)
        } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                Text(word)
                    .font(language.rowFont)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let count, count > 0 {
                    Text("\(count)").font(DarkFantasyTheme.loreLabel)
                }
            }
            .foregroundStyle(isChosen ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.loreInkSoft)
            .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin)
            .overlay(alignment: .bottom) {
                (isChosen ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.loreInkSoft.opacity(0.35))
                    .frame(height: isChosen ? 3 : 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

// MARK: - The small shelf

/// All eight volumes in a row over the contents: a tap lays another one open.
private struct LoreSmallShelf: View {
    let model: LoreLibraryModel
    let chosen: LoreVolume

    private var language: GameLanguage { model.language }
    /// Of the spine's height on the big shelf.
    private static let share: CGFloat = 0.7
    private static let lift: CGFloat = 10

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(LoreVolume.volumes) { spine($0) }
            }
            .frame(height: 162 * Self.share + Self.lift, alignment: .bottom)
            LinearGradient(colors: [DarkFantasyTheme.parchmentInkSoft, DarkFantasyTheme.parchmentInk], startPoint: .top, endPoint: .bottom)
                .frame(height: 6)
                .padding(.horizontal, -LayoutConstants.spaceXS)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 3, y: 3)
                .accessibilityHidden(true)
        }
    }

    private func spine(_ volume: LoreVolume) -> some View {
        let isChosen = volume.id == chosen.id
        // Volume VI is bound in bone: dark lettering.
        let isPale = volume.id == 5
        let height = volume.height * Self.share
        let head: CGFloat = 26
        return Button {
            HapticManager.light()
            model.pick(volume)
        } label: {
            Image(volume.spineAsset)
                .resizable()
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .overlay(alignment: .top) {
                    Text(volume.numeral ?? "")
                        .font(DarkFantasyTheme.loreLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 4)
                        .frame(height: head)
                        .padding(.top, 2)
                }
                .overlay(alignment: .bottom) {
                    Text(volume.spine(in: language))
                        .font(language.spineFont)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: height - head - 14, height: 28)
                        .rotationEffect(.degrees(-90))
                        .frame(width: 28, height: height - head - 14)
                        .padding(.bottom, 8)
                }
                .foregroundStyle(isPale ? DarkFantasyTheme.parchmentInk : DarkFantasyTheme.loreSpineInk)
                .shadow(color: isChosen ? DarkFantasyTheme.loreCandle : DarkFantasyTheme.bgAbyss.opacity(0.5), radius: isChosen ? 6 : 2, y: isChosen ? 0 : 2)
                .brightness(isChosen ? 0 : -0.08)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: isChosen ? -Self.lift : 0)
        .accessibilityLabel(language("Volume \(volume.numeral ?? ""), ", "Том \(volume.numeral ?? ""), ") + volume.title(in: language))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

// MARK: - The marked pages

private struct LoreMarksPage: View {
    let model: LoreLibraryModel

    private var language: GameLanguage { model.language }

    var body: some View {
        let marks = model.markedPages
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if let last = model.lastRead {
                    heading(language("YOU STOPPED AT", "ТЫ ОСТАНОВИЛСЯ"))
                    row(last, isMark: false)
                }
                heading(language("YOUR BOOKMARKS", "ТВОИ ЗАКЛАДКИ"))
                    .padding(.top, LayoutConstants.spaceSM)
                ForEach(marks) { row($0, isMark: true) }
                Text(marks.isEmpty
                     ? language("Nothing marked yet. Open the contents from a page, and the button below lays a ribbon in it.",
                                "Пока ни одной. Открой оглавление со страницы, и кнопка внизу заложит её лентой.")
                     : language("Tap the red ribbon to pull a bookmark out.", "Тапни по красной ленте, чтобы вынуть закладку."))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, LayoutConstants.spaceSM)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, LoreStage.pageFoot)
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
            .padding(.vertical, LayoutConstants.spaceXS)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ leaf: LoreLibraryModel.Leaf, isMark: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            VStack(alignment: .leading, spacing: 0) {
                LoreThingRibbon(title: leaf.title, font: leaf.isThing ? DarkFantasyTheme.loreRow : language.rowFont,
                                volume: leaf.volume, lean: 0) {
                    model.go(to: leaf.page)
                }
                Text(leaf.volume.title(in: language) + (leaf.place.map { language(", page \($0)", ", страница \($0)") } ?? ""))
                    .font(language.italicFont)
                    .foregroundStyle(DarkFantasyTheme.loreInkSoft)
                    .padding(.leading, LayoutConstants.spaceXS)
            }
            Spacer(minLength: 0)
            if isMark {
                Button {
                    HapticManager.light()
                    model.toggleMark(leaf.page)
                } label: {
                    Image("lore-bookmark")
                        .resizable()
                        .frame(width: 24, height: 38)
                        .frame(width: LayoutConstants.touchMin, height: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language("Remove the bookmark: ", "Вынуть закладку: ") + leaf.title)
            }
        }
        .padding(.vertical, LayoutConstants.spaceXS)
        .overlay(alignment: .top) { LoreRule() }
    }
}

// MARK: - A row of the contents

/// The end of a row in the contents: the reader's ribbon and the page's number.
struct LoreRowEnd: View {
    let model: LoreLibraryModel
    let page: LoreLibraryModel.Page

    private var language: GameLanguage { model.language }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            if model.isMarked(page) {
                Image("lore-bookmark")
                    .resizable()
                    .frame(width: 14, height: 22)
                    .accessibilityLabel(language("Bookmarked", "С закладкой"))
            }
            if let place = model.place(of: page) {
                Text("\(place)")
                    .font(DarkFantasyTheme.loreLabel)
                    .foregroundStyle(model.isHere(page) ? DarkFantasyTheme.loreRubric : DarkFantasyTheme.loreInkSoft)
                    .frame(minWidth: 24, alignment: .trailing)
                    .accessibilityLabel(language("page \(place)", "страница \(place)"))
            }
        }
    }
}

/// The row of the page the menu was opened from.
struct LoreHereMark: View {
    let language: GameLanguage

    var body: some View {
        Text(language("YOU ARE HERE", "ТЫ ЗДЕСЬ"))
            .font(DarkFantasyTheme.loreLabel)
            .foregroundStyle(DarkFantasyTheme.loreRubric)
    }
}
