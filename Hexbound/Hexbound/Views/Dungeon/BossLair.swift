import ImageIO
import SwiftUI

// MARK: - What the worlds say

/// The name of a boss's room and its line of story, the ones the living dungeon
/// writes over it. `places.json` is made from the worlds by `scripts/living_places.py`.
struct BossPlace: Decodable {
    let place: String
    let lore: String

    static func of(_ dungeonId: String, boss: Int) -> BossPlace? { all[dungeonId]?[safe: boss - 1] }

    private static let all: [String: [BossPlace]] = {
        guard let url = Bundle.main.url(forResource: "places", withExtension: "json", subdirectory: "LivingWorlds"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [BossPlace]].self, from: data)) ?? [:]
    }()
}

extension BossInfo {
    /// Where the Book tells about him: his own page once it is written (`LorePlace.homes`),
    /// the dungeon's page till then.
    func bookEntry(in dungeonId: String) -> String {
        let own = LoreKnown.entryId(title: name)
        return LorePlace.of(own) == .dungeon(dungeonId) ? own : LorePlace.dungeon(dungeonId).entryId
    }

    /// His page, asked for from where he lives. The dungeon's page and those of the bosses
    /// on the way open to whoever asks, a keeper's stays under wax till the level.
    func askBook(in dungeon: DungeonInfo) -> LoreLink {
        let entry = bookEntry(in: dungeon.id), home = LorePlace.dungeon(dungeon.id).entryId
        LoreKnown.learn(home)
        if id != dungeon.totalBosses { LoreKnown.learn(entry) }
        return LoreLink(id: entry)
    }
}

// MARK: - His room

/// The room a boss is fought in, out of the living dungeon's paintings. While the
/// dungeon's pack is not on the phone, the dungeon's pit stands in for it.
struct BossRoomPicture: View {
    let dungeonId: String
    let bossIndex: Int
    /// On a card: a small copy, so ten of them fit in memory.
    var isSmall = false

    @State private var picture: UIImage?

    private var isHere: Bool { LivingPacks.shared.state(of: dungeonId) == .here }

    var body: some View {
        ZStack {
            if let picture {
                Image(uiImage: picture)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                BossPitBackdrop(dungeonId: dungeonId, bossIndex: bossIndex)
            }
        }
        .task(id: isHere) {
            guard isHere, picture == nil else { return }
            let name = "lw-\(LivingWorlds.art(of: dungeonId))-r\(bossIndex)"
            let small = isSmall
            let found = await Task.detached(priority: .userInitiated) { BossRooms.picture(name, isSmall: small) }.value
            guard !Task.isCancelled, let found else { return }
            withAnimation(.easeOut(duration: MotionConstants.fast)) { picture = found }
        }
        .accessibilityHidden(true)
    }
}

/// Ten rooms at full size are 90 MB: they are read at the size of the screen and
/// the system may drop them.
private enum BossRooms {
    private static let kept: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 14
        return cache
    }()
    private static let longSide = 1500
    private static let smallSide = 900

    static func picture(_ name: String, isSmall: Bool = false) -> UIImage? {
        let key = (isSmall ? name + "-small" : name) as NSString
        if let old = kept.object(forKey: key) { return old }
        guard let data = NSDataAsset(name: name)?.data,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceShouldCacheImmediately: true,
                  kCGImageSourceThumbnailMaxPixelSize: isSmall ? smallSide : longSide,
              ] as CFDictionary) else { return nil }
        let picture = UIImage(cgImage: image)
        kept.setObject(picture, forKey: key)
        return picture
    }
}

// MARK: - The lair

/// One boss of the dungeon's page (Art, 2026-12-26: "cooler and more epic, the cards
/// are templated, there is no link to the lore"; prototype: the artifact "Hexbound:
/// логова боссов"). Not a card: his own room from edge to edge, he in it at full
/// height, his name and the room's story, and what he keeps. The rooms fade into
/// each other, so the page reads as the way down.
struct BossLair<Spoils: View>: View {
    let boss: BossInfo
    let dungeonId: String
    let state: BossState
    /// The last one stands bigger.
    let isKeeper: Bool
    let onBook: () -> Void
    @ViewBuilder let spoils: () -> Spoils

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var figure: CGFloat { isKeeper ? 420 : 350 }
    private var stage: CGFloat { isKeeper ? 440 : 392 }
    private var place: BossPlace? { BossPlace.of(dungeonId, boss: boss.id) }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            Color.clear.frame(height: stage)
            words
                // The name lies over his feet.
                .padding(.top, -LayoutConstants.space2XL)
            spoils()
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceLG)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) { figureInRoom }
        .background { room }
        // Under the cross that closes the lair.
        .overlay(alignment: .topTrailing) { ribbon.padding(.top, LayoutConstants.space2XL + LayoutConstants.spaceLG) }
        .overlay(alignment: .topLeading) {
            if state == .defeated {
                Image(decorative: "rush2-stamp-slain")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 138)
                    .rotationEffect(.degrees(-8))
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
                    .padding(.top, LayoutConstants.spaceLG)
                    .allowsHitTesting(false)
            }
        }
        .clipped()
    }

    private var room: some View {
        let drifts = !reduceMotion
        return Color.clear
            .overlay {
                BossRoomPicture(dungeonId: dungeonId, bossIndex: boss.id)
                    .padding(.vertical, -36)
                    // The room lags behind the page: it lies deeper than he does.
                    .visualEffect { content, proxy in
                        let middle = proxy.frame(in: .scrollView).midY
                        let away = middle - (proxy.bounds(of: .scrollView)?.height ?? 0) / 2
                        return content.offset(y: drifts ? min(32, max(-32, -away * 0.06)) : 0)
                    }
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.livingDark, location: 0),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.16),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.42),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.86), location: 0.7),
                    .init(color: DarkFantasyTheme.livingDark, location: 0.92),
                ], startPoint: .top, endPoint: .bottom)
            }
            .allowsHitTesting(false)
    }

    private var figureInRoom: some View {
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(RadialGradient(colors: [DarkFantasyTheme.livingDark.opacity(0.85), .clear],
                                     center: .center, startRadius: 0, endRadius: figure * 0.36))
                .frame(width: figure * 0.72, height: 38)
                .offset(y: LayoutConstants.spaceMS)
            BossArtImage(boss: boss, kind: .full)
                .bossIdle(amplitude: 3)
        }
        .frame(height: figure)
        .frame(height: stage, alignment: .bottom)
        .padding(.top, LayoutConstants.spaceLG)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// What the hero's level weighs against him, when he stands above the hero.
    private var gap: LevelGapLine? { boss.door?.levelGap }

    /// What VoiceOver says of him: who he is, slain or what his level costs, his tale.
    /// Built in steps: one long sum of strings is more than the compiler will weigh.
    private var spokenWords: String {
        var said = tr("\(boss.name), boss \(boss.id), level \(boss.level)", "\(boss.name.tr), босс \(boss.id), уровень \(boss.level)")
        if state == .defeated {
            said += tr(", slain", ", убит")
        } else if let gap {
            said += ". " + gap.spoken
        }
        let tale: String = place?.lore ?? boss.description
        return said + ". " + tale
    }

    private var words: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text([place?.place, tr("Level \(boss.level)", "Уровень \(boss.level)")].compactMap { $0 }.joined(separator: " · "))
                .font(DarkFantasyTheme.worldLevel)
                .foregroundStyle(DarkFantasyTheme.worldLine)
            // He stands above the hero: the server's own numbers of what that costs.
            if let gap, state != .defeated {
                Text(gap.line)
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(DarkFantasyTheme.danger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, LayoutConstants.spaceMD)
            }
            Text(boss.name.tr)
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(place?.lore ?? boss.description)
                .font(DarkFantasyTheme.tale)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, LayoutConstants.spaceMD)
        }
        .multilineTextAlignment(.center)
        .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
        .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(spokenWords))
        .accessibilityAddTraits(.isHeader)
    }

    /// The Library's own ribbon, in the colour of the volume of trials and beasts.
    private var ribbon: some View {
        Button(action: onBook) {
            Text(tr("In the Book", "В Книге"))
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.loreRibbonInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 1, y: 1)
                .padding(.leading, 40)
                .padding(.trailing, LayoutConstants.spaceMD)
                .frame(minHeight: LayoutConstants.touchMin)
                .background {
                    Image(decorative: "lore-ribbon-4")
                        .resizable()
                        // Its torn end looks into the room.
                        .scaleEffect(x: -1)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 3)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(boss.name) in the Book"))
    }
}

// MARK: - The lair on a card

/// A boss on the dungeon's page, two in a row (Art, 2026-12-27): the same room and the
/// same figure as in his lair, in the item card's painted frame. The next one to fight
/// stands in the gold frame.
struct BossLairCard<Loot: View>: View {
    let boss: BossInfo
    let dungeonId: String
    let state: BossState
    let isNext: Bool
    @ViewBuilder let loot: () -> Loot

    private static var height: CGFloat { 272 }
    /// The room stays behind the frame's rails.
    private static var rail: CGFloat { 5 }

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .overlay { room.padding(Self.rail) }
            .overlay(alignment: .bottom) {
                BossArtImage(boss: boss, kind: .full)
                    .frame(height: 166)
                    .padding(.horizontal, Self.rail)
                    .padding(.bottom, 92)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: LayoutConstants.spaceXS) {
                    Text(boss.name.tr)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
                        .shadow(color: DarkFantasyTheme.livingDark, radius: 6)
                    loot().frame(height: 46)
                }
                .padding(.horizontal, LayoutConstants.spaceMD)
                .padding(.bottom, 20)
            }
            .clipped()
            .overlay {
                Image(decorative: isNext ? "item-frame-legendary" : "item-frame-common")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: isNext ? DarkFantasyTheme.worldLine.opacity(0.7) : .clear, radius: 6)
            }
            .overlay(alignment: .topTrailing) {
                Text("\(boss.level)")
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textOnGold)
                    .frame(width: 34, height: 34)
                    .background { Image(decorative: "hero-level-seal").resizable().scaledToFit() }
                    .padding(LayoutConstants.spaceSM)
            }
            .overlay(alignment: .topLeading) {
                if state == .defeated {
                    Image(decorative: "rush2-stamp-slain")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 84)
                        .rotationEffect(.degrees(-8))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                        .padding(.top, LayoutConstants.spaceSM)
                        .padding(.leading, LayoutConstants.spaceXS)
                }
            }
            .contentShape(Rectangle())
    }

    private var room: some View {
        Color.clear
            .overlay { BossRoomPicture(dungeonId: dungeonId, bossIndex: boss.id, isSmall: true) }
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.3), location: 0),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.2),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0.45),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.9), location: 0.72),
                    .init(color: DarkFantasyTheme.livingDark, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
    }
}
