//
//  LiveCallBanner.swift
//  Hexbound
//
//  Live duels (docs/06_game_systems/LIVE_DUELS.md): somebody calls the hero to
//  a table right now. On the hub it stands under the hero's widget, first among
//  the banners (`HubView`); the call itself comes from `LiveDuelCenter`.
//
//  It is the challenge banner's own strip (`ForgedBannerStrip`) with a fuse:
//  the call rings only while the one who made it is still waiting, so it burns
//  down and goes. FIGHT sits the hero down; NOT NOW tells a waiting table at
//  once, and leaves a challenge in the mail for later.
//

import SwiftUI

struct LiveCallBanner: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let call: LiveCall

    private var center: LiveDuelCenter { LiveDuelCenter.shared }
    private var ends: Date { center.until[call.id] ?? Date() }
    /// The whole length of the fuse: a kept chair waits 30 s, a challenge rings 45.
    private var span: Double { call.type == "table" ? 30 : 45 }
    /// He took up a challenge of mine and sits at its table.
    private var answersMyChallenge: Bool { call.type == "table" && !call.isFriendly }

    private var title: String {
        let name = call.from.characterName
        if answersMyChallenge { return tr("\(name) Took Up Your Challenge", "\(name) принимает твой вызов") }
        return call.isFriendly ? tr("\(name) Calls You to a Duel", "\(name) зовёт тебя на дуэль") : tr("\(name) Challenges You", "\(name) бросает тебе вызов")
    }

    private var line: String {
        let who = tr("Lv.\(call.from.level) \(call.from.classEnum.displayName)", "Ур.\(call.from.level) \(call.from.classEnum.displayName)")
        if answersMyChallenge { return tr("\(who) waits at the table", "\(who) ждёт за столом") }
        return call.isFriendly ? tr("\(who) · nothing at stake", "\(who) · на кону ничего") : tr("\(who) · rating and gold at stake", "\(who) · на кону рейтинг и золото")
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceSM) {
                AvatarImageView(
                    skinKey: call.from.avatar,
                    characterClass: call.from.classEnum,
                    size: 36,
                    deterministicSeed: call.from.id
                )
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                .frame(width: 44, height: 44)
                .background(ForgedIconPlate(kind: .iron))
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(title)
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(line)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 0)
            }

            // LIVE stands by the fuse, not by the words. Beside them it took a
            // quarter of the line: "Lv.27 Assassin · rating and gold at stake"
            // and a long name's title were both cut (the pictures of 2026-12-29).
            HStack(spacing: LayoutConstants.spaceSM) {
                ForgedTag(text: tr("LIVE", "ВЖИВУЮ"), ink: DarkFantasyTheme.danger, dot: DarkFantasyTheme.danger)
                    .accessibilityHidden(true)
                LiveFuse(ends: ends, span: span, height: 14)
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    center.accept(call, appState: appState)
                } label: {
                    Text(answersMyChallenge ? tr("Sit Down", "Сесть за стол") : tr("Fight", "В бой"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.compactFight)

                Button {
                    center.putOff(call)
                } label: {
                    Text(tr("Not Now", "Не сейчас"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
                .accessibilityHint(call.type == "table"
                                   ? tr("Their shadow fights in your place", "Тогда с тобой подерётся его тень")
                                   : tr("The challenge stays in your mail", "Вызов останется в почте"))
            }
        }
        .modifier(ForgedBannerStrip(tint: DarkFantasyTheme.btnOrangePrimary))
        .glowPulse(color: DarkFantasyTheme.btnOrangePrimary, intensity: 0.35, isActive: !reduceMotion)
        .transition(.opacity.combined(with: .move(edge: .top)))
        // The fuse burnt out: whoever called waits no longer.
        .task(id: call.id) {
            while !Task.isCancelled {
                let left = ends.timeIntervalSinceNow
                if left <= 0 {
                    center.drop(call)
                    return
                }
                try? await Task.sleep(for: .seconds(min(left, 1)))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title). \(line)")
    }
}
