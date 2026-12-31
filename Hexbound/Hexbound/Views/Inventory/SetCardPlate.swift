import SwiftUI

// A Brood set on the item card: its six pieces, the ones that work lit, and what the
// next one gives. A tap opens the set's page.

/// The six pieces in a row.
struct SetPiecesRow: View {
    let set: BroodSet
    let lit: Set<String>
    var side: CGFloat = 36

    var body: some View {
        HStack(spacing: 0) {
            ForEach(set.pieces) { piece in
                Image(decorative: piece.imageKey)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .setPieceLight(lit.contains(piece.catalogId))
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// A piece the hero does not have is a dark cut-out of itself.
    func setPieceLight(_ isLit: Bool) -> some View {
        saturation(isLit ? 1 : 0)
            .brightness(isLit ? 0 : -0.24)
            .opacity(isLit ? 1 : 0.85)
    }
}

struct SetCardPlate: View {
    let set: BroodSet
    let lit: Set<String>
    let count: String
    let line: String
    let ink: Color
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: LayoutConstants.space2XS) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(set.name)
                        .foregroundStyle(set.tier.ink)
                    Spacer(minLength: LayoutConstants.spaceXS)
                    Text(count)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }
                .font(DarkFantasyTheme.itemCardLabel)
                .lineLimit(1)
                SetPiecesRow(set: set, lit: lit)
                Text(line)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .itemCardPlate(tint: set.tier.ink, inset: LayoutConstants.spaceMD)
            .contentShape(Rectangle())
        }
        .buttonStyle(.scalePress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Set \(set.name), \(count). \(line)")
        .accessibilityHint("Opens the set")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - What the sheet says about a set

extension ItemDetailSheet {
    /// The item's own set, once the book is here.
    var ownSet: BroodSet? { SetBookStore.shared.set(of: item.catalogId) }

    var setRank: SetRank? { SetRank(catalogId: item.catalogId) }

    /// The set the hero would break by putting this on.
    var brokenSet: (set: BroodSet, now: SetProgress, after: SetProgress)? {
        guard showsCompare, dropMode == nil, let worn = comparedItem,
              let set = SetBookStore.shared.set(of: worn.catalogId), !set.holds(item.catalogId) else { return nil }
        let have = appState.wornCatalogIds
        let now = SetProgress(set, having: have)
        let after = SetProgress(set, having: have.subtracting([worn.catalogId ?? ""]))
        return after.step < now.step ? (set, now, after) : nil
    }

    @ViewBuilder
    var setPlate: some View {
        if let set = ownSet {
            let have = appState.wornCatalogIds
            let now = SetProgress(set, having: have)
            // On the hero the count is what works; in the hand it counts as if he wore it.
            let with = have.union([item.catalogId ?? ""])
            let after = SetProgress(set, having: isBroken ? have : with)
            let wins = !isEquipped && after.step > now.step
            SetCardPlate(
                set: set,
                lit: with,
                count: after.count,
                line: wins ? tr("Wear it: \(SetProgress.gift(after.step, set))", "Надень: \(SetProgress.gift(after.step, set))") : after.next(set),
                ink: wins || after.isFull ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardEffect
            ) { openSet = set }
        } else if let broken = brokenSet {
            SetCardPlate(
                set: broken.set,
                lit: appState.wornCatalogIds.subtracting([comparedItem?.catalogId ?? ""]),
                count: tr("Drops to \(broken.after.count)", "Упадёт до \(broken.after.count)"),
                line: tr("You lose: \(SetProgress.gift(broken.now.step, broken.set))", "Потеряешь: \(SetProgress.gift(broken.now.step, broken.set))"),
                ink: DarkFantasyTheme.itemCardLoss
            ) { openSet = broken.set }
        }
    }

    /// Who has what the hero still misses, while there is no comparison to read.
    @ViewBuilder
    var setSourceFact: some View {
        if let set = ownSet, dropMode == nil, shopMode == nil, !showsCompare {
            let have = appState.ownedPieces(of: set).union([item.catalogId ?? ""])
            if let missing = set.pieces.first(where: { !have.contains($0.catalogId) }), let beast = set.beast(for: missing) {
                ItemCardFact(label: tr("\(beast.name) has \(missing.isWeapon ? "its weapon" : "the rest")", "\(missing.isWeapon ? "Его оружие" : "Остальное") у твари: \(beast.name.tr)"), value: "\(beast.dropChance)%")
            }
        }
    }
}
