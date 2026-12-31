import SwiftUI

// The painted parts of the item card (2026-12-27, Art: "custom everywhere", "split it
// into widgets so there is no mess"): each fact on its own forged plate, arrows and
// signs from the game's art, never a glyph of the font.

// MARK: - Change against the worn piece

/// "▲7" with a painted arrow.
struct ItemDelta: View {
    let delta: Int
    var font: Font = DarkFantasyTheme.itemCardDelta
    var arrow: CGFloat = 16

    var body: some View {
        if delta != 0 {
            HStack(spacing: LayoutConstants.space2XS) {
                Image(decorative: delta > 0 ? "item-delta-up" : "item-delta-down")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: arrow, height: arrow * 1.25)
                Text("\(abs(delta))")
                    .font(font)
                    .monospacedDigit()
                    .foregroundStyle(delta > 0 ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardLoss)
            }
            .fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(delta > 0 ? "up \(delta)" : "down \(-delta)")
        }
    }
}

// MARK: - Plates of the card

extension View {
    /// One fact, one forged plate, as wide as the card's text.
    /// `inset` 16 keeps words at the plate's ends clear of its cut corners.
    func itemCardPlate(tint: Color? = nil, inset: CGFloat = LayoutConstants.spaceMS) -> some View {
        frame(maxWidth: .infinity)
            .padding(.horizontal, inset)
            .padding(.vertical, LayoutConstants.spaceSM)
            .forgedWell(tint: tint)
    }
}

/// A sentence with a painted sign before it.
struct ItemCardLine: View {
    let text: String
    var icon: String? = nil
    var ink: Color = DarkFantasyTheme.itemCardEffect

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if let icon {
                Image(decorative: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 26, height: 26)
            }
            Text(text)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(ink)
                .multilineTextAlignment(icon == nil ? .center : .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .itemCardPlate()
        .accessibilityElement(children: .combine)
    }
}

/// A name on the left, its value on the right.
struct ItemCardFact: View {
    let label: String
    let value: String
    var icon: String? = nil
    var ink: Color = DarkFantasyTheme.goldBright

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(label)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: LayoutConstants.spaceXS)
            if let icon {
                Image(decorative: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 22, height: 22)
            }
            Text(value)
                .font(DarkFantasyTheme.itemCardValue)
                .foregroundStyle(ink)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .itemCardPlate(inset: LayoutConstants.spaceMD)
        .accessibilityElement(children: .combine)
    }
}

/// A bar with its words above it: health, wear, stamina, the chance of a strike.
struct ItemCardBar<Value: View>: View {
    let label: String
    var ink: Color = DarkFantasyTheme.textSecondary
    let fraction: Double
    var tint: Color? = nil
    var rest: Color? = nil
    /// The part that is there already; what comes on top of it is drawn brighter.
    var base: Double? = nil
    @ViewBuilder var value: () -> Value

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(label)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: LayoutConstants.spaceXS)
                value()
            }
            ForgedProgressBar(fraction: fraction, height: 22, tint: tint, restTint: rest, base: base)
        }
        .itemCardPlate(inset: LayoutConstants.spaceMD)
        .accessibilityElement(children: .combine)
    }
}

/// How many the hero has: the things themselves side by side, up to five, and the number.
struct ItemCardStock: View {
    let item: Item
    let count: Int

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(count == 1 ? tr("The last one", "Последнее") : tr("In your bag", "В сумке"))
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize()
            Spacer(minLength: 0)
            HStack(spacing: -14) {
                ForEach(0..<min(count, 5), id: \.self) { _ in
                    ItemImageView(
                        imageKey: item.resolvedImageKey,
                        imageUrl: item.imageUrl,
                        systemIcon: item.consumableIcon,
                        systemIconColor: item.consumableIconColor,
                        placeholderIcon: item.itemType.icon
                    )
                    .autoLoad()
                    .frame(width: 38, height: 38)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                }
            }
            Text("×\(count)")
                .font(DarkFantasyTheme.itemCardStat)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .monospacedDigit()
                .fixedSize()
        }
        .itemCardPlate(inset: LayoutConstants.spaceMD)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count == 1 ? "The last one in your bag" : "\(count) in your bag")
    }
}

// MARK: - Marks beside the art

/// What stands to the left of the art: one word under one sign. The tale's book on
/// the right is the same size at the same height.
struct ItemCardMark: View {
    enum Sign {
        case picture(String)
        /// "+7" on the ember tab, "×3" on the iron one.
        case tab(String, hot: Bool)
        case worn
    }

    let sign: Sign
    let word: String

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Group {
                switch sign {
                case .picture(let name):
                    Image(decorative: name)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                case .tab(let text, let hot):
                    ItemSlotTab(kind: hot ? .levelHot : .level, text: text,
                                ink: hot ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk,
                                height: 30)
                case .worn:
                    ItemSlotWornTag(width: 36)
                }
            }
            .frame(width: LayoutConstants.itemCardMark, height: LayoutConstants.itemCardMark)
            Text(word)
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
        }
        .frame(width: LayoutConstants.itemCardMark + LayoutConstants.spaceMS)
        .accessibilityElement(children: .combine)
    }
}

/// The thing's level in the wax seal on the card's corner; red while the hero is below it.
struct ItemLevelSeal: View {
    let level: Int
    var tooHigh: Bool = false
    var size: CGFloat = LayoutConstants.itemCardSeal

    var body: some View {
        Text("\(level)")
            .font(DarkFantasyTheme.heroSealLevel)
            .monospacedDigit()
            .foregroundStyle(tooHigh ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textOnGold)
            .frame(width: size, height: size)
            .background {
                Image(decorative: tooHigh ? "item-level-seal-red" : "hero-level-seal")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tooHigh ? "Level \(level), above yours" : "Level \(level)")
    }
}

/// The cross on the other corner, the seal's size.
struct ItemCardClose: View {
    var label: String = tr("Close", "Закрыть")
    let action: () -> Void

    var body: some View {
        Button {
            SFXManager.shared.play(.uiClose)
            action()
        } label: {
            Image(decorative: "fk-mark-cross")
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
        }
        .buttonStyle(.forgedIcon(.round, size: LayoutConstants.itemCardSeal))
        .accessibilityLabel(label)
    }
}

// MARK: - Small plates under the gold button

/// A picture over a word on the square iron plate.
struct ItemPlateButton: View {
    let title: String
    let picture: String
    var short: Bool = false
    var accessibility: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: LayoutConstants.space2XS) {
                Image(decorative: picture)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: short ? 20 : 32)
                Text.plate(title, number: DarkFantasyTheme.itemCardActionNumber)
                    .font(DarkFantasyTheme.itemCardAction)
                    .foregroundStyle(DarkFantasyTheme.forgedInkIron)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 0, y: 1)
            }
            .padding(.horizontal, LayoutConstants.spaceSM)
            .frame(maxWidth: LayoutConstants.itemCardPlateWidth)
            .frame(height: short ? LayoutConstants.itemCardPlateHeightSmall : LayoutConstants.itemCardPlateHeight)
        }
        .buttonStyle(ItemPlateButtonStyle())
        .accessibilityLabel(accessibility ?? title)
    }
}

/// One more, one less: the painted plus of an empty slot, and the same with its upright cut off.
struct ItemStepButton: View {
    enum Sign { case plus, minus }

    let sign: Sign
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.light()
            action()
        } label: {
            Image(decorative: "slot-plus")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .mask {
                    if sign == .plus { Rectangle() } else { Rectangle().padding(.vertical, 11) }
                }
                .frame(width: 32, height: 32)
                .frame(width: LayoutConstants.itemCardPlateHeightSmall, height: LayoutConstants.itemCardPlateHeightSmall)
                .saturation(isOn ? 1 : 0)
                .opacity(isOn ? 1 : 0.45)
        }
        .buttonStyle(ItemPlateButtonStyle())
        .disabled(!isOn)
        .accessibilityLabel(sign == .plus ? "One more" : "One less")
    }
}

private struct ItemPlateButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 1 : 0)
            .background {
                Image(decorative: configuration.isPressed ? "fk-icon-iron-pressed" : "fk-icon-iron")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 3, y: 2)
            }
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { SFXManager.shared.play(.uiTap) }
            }
    }
}

/// "Repair (coin) 750": the price in the plate's own ink, big enough to read.
struct PlatePrice: View {
    let word: String
    let amount: Int
    var isGem = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS + 2) {
            Text.plate(word)
            Image(decorative: isGem ? "icon-gems" : "icon-gold")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 26, height: 26)
                .saturation(isEnabled ? 1 : 0.2)
            Text(amount.formatted())
                .font(DarkFantasyTheme.itemCardStatTight)
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(word) for \(amount) \(isGem ? "gems" : "gold")")
    }
}

extension Text {
    /// Words in the button's face, numbers in Oswald: Pirata's zero reads as an eight.
    static func plate(_ string: String, number: Font = DarkFantasyTheme.numeral) -> Text {
        var out = Text(verbatim: "")
        var run = ""
        var isNumber = false
        func isPart(_ c: Swift.Character) -> Bool { c.isNumber || c == "+" || c == "," || c == "%" || c == "×" }
        for c in string {
            let part = isPart(c)
            if part != isNumber, !run.isEmpty {
                out = out + (isNumber ? Text(verbatim: run).font(number) : Text(verbatim: run))
                run = ""
            }
            isNumber = part
            run.append(c)
        }
        return out + (isNumber ? Text(verbatim: run).font(number) : Text(verbatim: run))
    }
}

// MARK: - Nothing above an open card

extension View {
    /// The header's buttons step out while an item card is open: the card is all there is
    /// to press (Art, 2026-12-27: "the back arrow must not stay on top of it").
    func steppedAside(_ isAside: Bool) -> some View {
        opacity(isAside ? 0 : 1)
            .allowsHitTesting(!isAside)
            .accessibilityHidden(isAside)
    }
}
