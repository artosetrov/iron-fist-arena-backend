import SwiftUI

/// The hero's sets on shelves, one to a rank: under his bag, beside the chest.
struct SetBookSection: View {
    let onOpen: (BroodSet) -> Void
    let onHunts: () -> Void

    @Environment(AppState.self) private var appState
    private var book: SetBookStore { SetBookStore.shared }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            if book.failed {
                ErrorStateView.loadFailed(message: nil) { Task { await book.load(appState) } }
            } else if book.sets.isEmpty {
                HexPulseLoader(.compact)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, LayoutConstants.spaceLG)
            } else {
                ForEach(book.sets) { set in
                    Button { onOpen(set) } label: { SetShelf(set: set, owned: appState.ownedPieces(of: set)) }
                        .buttonStyle(.scalePress)
                }
                Button(tr("Who Holds the Sets", "У кого сеты"), action: onHunts)
                    .buttonStyle(.secondary)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .task { await book.load(appState) }
    }
}

private struct SetShelf: View {
    let set: BroodSet
    let owned: Set<String>

    private static let height: CGFloat = 150

    var body: some View {
        let have = SetProgress(set, having: owned)
        let isShut = have.total == 0
        HStack(spacing: LayoutConstants.spaceMS) {
            SetFigure(set: set, lit: owned, isDoll: true)
                .frame(width: 78)
                .padding(.vertical, LayoutConstants.spaceSM)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                SetRankLine(set: set, showsLevel: true)
                Text(set.name)
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(set.unlocked || !isShut ? have.count : tr("Opens at Level \(set.level)", "Откроется на уровне \(set.level)"))
                    .font(DarkFantasyTheme.itemCardDelta)
                    .foregroundStyle(have.isFull ? DarkFantasyTheme.textSuccess
                                     : set.unlocked ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textDanger)
                Text(line(have))
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .frame(height: Self.height)  // lettering: fits — four lines of 16 to 32 pt in 150
        .background {
            GeometryReader { geo in
                Image(decorative: set.tier.backdrop)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [DarkFantasyTheme.bgAbyss.opacity(0.15), DarkFantasyTheme.bgAbyss.opacity(0.85)],
                            startPoint: .leading, endPoint: UnitPoint(x: 0.45, y: 0.5)
                        )
                    }
                    .opacity(isShut ? 0.25 : 0.6)
            }
            .padding(LayoutConstants.spaceSM)
            .allowsHitTesting(false)
        }
        .forgedWell()
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(set.name), \(set.tier.title), level \(set.level). \(have.count). \(line(have))")
        .accessibilityAddTraits(.isButton)
    }

    private func line(_ have: SetProgress) -> String {
        if set.beasts.isEmpty && have.total == 0 { return tr("Nobody has cut it yet", "Его ещё никто не срезал") }
        if have.isFull && !have.hasWeapon { return tr("Its weapon is still out there", "Его оружие всё ещё где-то там") }
        return have.next(set)
    }
}

/// Six beasts, two to a rank.
struct SetHuntsView: View {
    @Environment(\.dismiss) private var dismiss
    private var sets: [BroodSet] { SetBookStore.shared.sets.filter { !$0.beasts.isEmpty } }

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-armory", scrim: .text)
            VStack(spacing: LayoutConstants.spaceSM) {
                HStack {
                    Color.clear.frame(width: LayoutConstants.itemCardSeal, height: 1)
                    Text(tr("Who Holds the Sets", "У кого сеты"))
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                    ItemCardClose { dismiss() }
                }
                Text(tr("The first win of the day over each beast can drop a piece. The ones you miss come first.", "Первая победа дня над каждой тварью может дать часть сета. Те, которых у тебя нет, падают первыми."))
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    VStack(spacing: LayoutConstants.spaceSM) {
                        ForEach(sets) { set in
                            SetRankLine(set: set, showsLevel: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, LayoutConstants.spaceXS)
                            ForEach(set.beasts) { BeastRow($0) }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceXS)
        }
    }
}

/// Over the bag: the suit he is closest to, and one press to put on what he has of it.
struct SetBagStrip: View {
    let vm: InventoryViewModel
    let onOpen: (BroodSet) -> Void

    @Environment(AppState.self) private var appState

    /// The set with the most pieces on him and in the bag, from two up.
    private var best: (set: BroodSet, ready: [Item], have: SetProgress)? {
        var found: (set: BroodSet, ready: [Item], have: SetProgress)?
        for set in SetBookStore.shared.sets {
            let mine = vm.items.filter { set.holds($0.catalogId) }
            let have = SetProgress(set, having: Set(mine.compactMap(\.catalogId)))
            guard have.total >= 2, have.total > (found?.have.total ?? 0) else { continue }
            let worn = Set(mine.filter { $0.isEquipped == true }.compactMap(\.catalogId))
            var taken = worn
            let ready = mine.filter { item in
                guard item.isEquipped != true, (item.durability ?? 1) > 0, vm.canEquip(item),
                      let id = item.catalogId, !taken.contains(id) else { return false }
                taken.insert(id)
                return true
            }
            found = (set, ready, have)
        }
        return found
    }

    var body: some View {
        if let best {
            HStack(spacing: LayoutConstants.spaceMS) {
                Button { onOpen(best.set) } label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Image(decorative: best.set.tier.sign)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(best.set.name)
                                .font(DarkFantasyTheme.cardTitle)
                                .foregroundStyle(best.set.tier.ink)
                            Text(best.have.count)
                                .font(DarkFantasyTheme.itemCardLabel)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.scalePress)
                .accessibilityLabel("Set \(best.set.name), \(best.have.count)")
                if !best.ready.isEmpty {
                    Button(tr("Wear All", "Надеть всё")) { Task { await vm.wearAll(best.ready, of: best.set.name) } }
                        .buttonStyle(.compactPrimary)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedWell(tint: best.set.tier.ink)
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
    }
}
