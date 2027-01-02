import SwiftUI

/// The current NPC tutorial quest on the Hub, as one compact row in the
/// style of the reward banners: what to do, how far along, and a small button
/// that says where it takes you. Who asks stands over it (`QuestTalk`).
///
/// Was a card with the NPC's paragraph, a bar and a full-width gold "GO" —
/// a giant button with no destination (Art, 2026-12-16). The row shows the
/// goal in a few words instead.
struct TutorialQuestBanner: View {
    let questId: String
    let title: String
    /// Short goal, a few words ("Win 3 Arena fights").
    let goal: String
    /// The NPC's full line, for VoiceOver.
    let npcMessage: String
    /// Where the button goes ("ARENA").
    let destination: String
    /// Gold the quest pays (0 = none or already paid on this account).
    var rewardGold: Int = 0
    /// A consumable the quest pays, e.g. "health_potion_medium".
    var rewardConsumable: String? = nil
    var rewardConsumableAmount: Int = 0
    let progress: Int
    let target: Int
    let isCompleted: Bool
    let rewardClaimed: Bool
    let onTap: () -> Void
    let onClaim: () -> Void

    private var progressFraction: CGFloat {
        guard target > 0 else { return 0 }
        return min(CGFloat(progress) / CGFloat(target), 1.0)
    }

    var body: some View {
        if rewardClaimed { EmptyView() } else {
            HStack(spacing: LayoutConstants.spaceSM) {
                // What to do and what you get lead; the quest's name is for
                // VoiceOver only (Art, 2026-12-16: "важнее что сделать и что
                // получишь, чем заголовок").
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(goal)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    HStack(spacing: LayoutConstants.spaceSM) {
                        rewardRow
                        Spacer(minLength: 0)
                        Text("\(progress)/\(target)")
                            .font(DarkFantasyTheme.badge)
                            .monospacedDigit()
                            .foregroundStyle(isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.textSecondary)
                    }
                    progressBar
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(title). \(goal). \(rewardSpoken) Progress \(progress) of \(target)."))

                Spacer(minLength: LayoutConstants.spaceXS)

                if isCompleted {
                    Button {
                        HapticManager.success()
                        SFXManager.shared.play(.uiRewardClaim)
                        onClaim()
                    } label: {
                        Text(tr("Claim", "Забрать")).frame(minWidth: 60)
                    }
                    .buttonStyle(.compactPrimary)
                } else {
                    Button {
                        HapticManager.selection()
                        SFXManager.shared.play(.uiTap)
                        onTap()
                    } label: {
                        HStack(spacing: LayoutConstants.space2XS) {
                            Text(destination)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            GameGlyph("chevron.right")
                                .font(DarkFantasyTheme.badge)
                        }
                        .frame(minWidth: 60)
                    }
                    .buttonStyle(.compactPrimary)
                    .accessibilityLabel("Go to \(destination)")
                }
            }
            .padding(.leading, LayoutConstants.spaceSM)
            .modifier(ForgedBannerStrip(tint: isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.gold))
            .contentShape(Rectangle())
            .onTapGesture { if !isCompleted { onTap() } }
            .accessibilityElement(children: .contain)
            .accessibilityHint(Text(npcMessage))
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(DarkFantasyTheme.bgDarkPanel)
                Capsule()
                    .fill(isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.gold)
                    .frame(width: geo.size.width * progressFraction)
                    .animation(.easeOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: 3)
    }

    /// "+300 gold · 1 potion", in the style of the reward banners above it.
    @ViewBuilder
    private var rewardRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if rewardGold > 0 {
                HStack(spacing: LayoutConstants.space2XS) {
                    Image("icon-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                    Text("+\(rewardGold)")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            if let consumable = rewardConsumable, rewardConsumableAmount > 0 {
                let meta = ConsumableCatalog.metadata(consumableType: consumable, catalogId: consumable, imageKey: consumable)
                HStack(spacing: LayoutConstants.space2XS) {
                    if let key = meta?.imageKey, UIImage(named: key) != nil {
                        Image(key)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                    } else {
                        GameGlyph(meta?.systemIcon ?? "cross.vial")
                            .font(DarkFantasyTheme.badge)
                            .foregroundStyle(DarkFantasyTheme.hpBlood)
                    }
                    Text("×\(rewardConsumableAmount)")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }
            }
        }
    }

    private var rewardSpoken: String {
        var parts: [String] = []
        if rewardGold > 0 { parts.append(tr("Reward \(rewardGold) gold.", "Награда: \(rewardGold) золота.")) }
        if let consumable = rewardConsumable, rewardConsumableAmount > 0 {
            parts.append("\(rewardConsumableAmount) \(ConsumableCatalog.displayName(forKnownOrRaw: consumable)).")
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Quest medallion (Hub right rail)

/// The current NPC quest as a round icon in the Hub's right rail, next to
/// Daily Login / Daily Quests / Inbox. Grotmund's painted medallion with a
/// gold progress ring (1/3 = a third of the ring) and a glow that keeps
/// blinking while the quest is open. Tapping it opens `QuestTalk`.
/// Replaced the full-width banner, which covered the city (Art, 2026-12-17).
struct QuestMedallionIcon: View {
    let progress: Int
    let target: Int
    let isCompleted: Bool
    var size: CGFloat = 62
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blink = false

    private var fraction: CGFloat {
        guard target > 0 else { return 0 }
        return min(CGFloat(progress) / CGFloat(target), 1)
    }

    private let ringColor = DarkFantasyTheme.goldBright

    var body: some View {
        Button {
            HapticManager.selection()
            SFXManager.shared.play(.uiOpen)
            action()
        } label: {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    // Blinking halo
                    Circle()
                        .fill(ringColor.opacity(blink ? 0.45 : 0.05))
                        .frame(width: size + LayoutConstants.spaceSM, height: size + LayoutConstants.spaceSM)
                        .blur(radius: 8)
                    Image("hud-quest-keeper")
                        .resizable()
                        .scaledToFit()
                        .frame(width: size, height: size)
                    // Progress track + ring over the medallion's rim
                    Circle()
                        .stroke(DarkFantasyTheme.bgAbyss.opacity(0.6), lineWidth: 4)
                        .frame(width: size + 2, height: size + 2)
                    Circle()
                        .trim(from: 0, to: max(fraction, 0.02))
                        .stroke(ringColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: size + 2, height: size + 2)
                        .shadow(color: ringColor.opacity(blink ? 0.9 : 0.3), radius: blink ? 6 : 2)
                        .animation(MotionConstants.smooth, value: fraction)
                }

                // The stud means "take it": a quest under way shows only how far it is.
                if isCompleted {
                    CountStud(mark: "!")
                } else {
                    Text("\(progress)/\(target)")
                        .font(DarkFantasyTheme.badge)
                        .monospacedDigit()
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .padding(.horizontal, LayoutConstants.spaceXS)
                        .padding(.vertical, LayoutConstants.space2XS)
                        .background(Capsule().fill(DarkFantasyTheme.bgAbyss.opacity(0.9)))
                        .overlay(Capsule().stroke(ringColor.opacity(0.7), lineWidth: 1))
                        .offset(x: LayoutConstants.spaceXS, y: -LayoutConstants.space2XS)
                }
            }
            .frame(width: size + LayoutConstants.spaceSM, height: size + LayoutConstants.spaceSM)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onAppear {
            guard !reduceMotion else { blink = true; return }
            withAnimation(MotionConstants.pulse) { blink = true }
        }
        .accessibilityLabel(isCompleted ? "Quest complete, claim your reward" : "Quest, \(progress) of \(target)")
    }
}

/// The quest behind the medallion: Grotmund waist-up over his words, like any keeper
/// (`KeeperTalkSheet`), and under the bubble the quest's row with the button that goes there.
///
/// Was a forged panel with the bubble and the row framed inside it (Art, 2026-12-27: "what is
/// this modal inside a modal"): nothing here stands in a frame of its own but those two.
/// Shown in a clear `fullScreenCover`; open and close it inside `withTransaction(.keeperTalk)`.
struct QuestTalk<Row: View>: View {
    let message: String
    @ViewBuilder let row: () -> Row

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typing = NPCTyping()
    @State private var isShown = false
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private var line: NPCLine { NPCLine.said(message, in: language) }
    private var isTyping: Bool { typing.isBusy(with: line) }

    var body: some View {
        ZStack {
            Button(action: close) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .ignoresSafeArea()
            .accessibilityLabel("End the talk")

            GeometryReader { geo in
                VStack(alignment: .leading, spacing: 0) {
                    TalkPortrait(asset: NPCSpeaker.tavern.portrait, beat: message,
                                 // What the bubble and the row leave him.
                                 height: min(236, max(96, geo.size.height - 340)), isSpeaking: isTyping)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: finish)
                        .padding(.bottom, LayoutConstants.spaceXS)
                    NPCSpokenLine(line: line, typing: typing)
                        // Two lines and three stand equally tall.
                        .frame(minHeight: 84, alignment: .topLeading)
                        .npcBubble(name: language.city(NPCSpeaker.tavern.name), tail: .top(62))
                        .contentShape(Rectangle())
                        .onTapGesture(perform: finish)
                    // Waits for his last letter; a touch on it meanwhile lets him finish.
                    row()
                        .allowsHitTesting(!isTyping)
                        .opacity(isTyping ? 0.22 : 1)
                        .animation(.easeOut(duration: MotionConstants.fast), value: isTyping)
                        .accessibilityHidden(isTyping)
                        .overlay {
                            if isTyping {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture(perform: finish)
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.top, LayoutConstants.spaceMS)
                }
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.top, 70)
                .padding(.bottom, LayoutConstants.spaceSM)
                .background { TalkShade().ignoresSafeArea(edges: .bottom) }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            }
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown || reduceMotion ? 0 : 40)
        }
        .accessibilityAction(.escape) { close() }
        .onAppear {
            // With VoiceOver on, VoiceOver alone reads the bubble.
            if !UIAccessibility.isVoiceOverRunning { NPCVoice.shared.speakOnce(message, in: language) }
            withAnimation(.easeOut(duration: MotionConstants.fast)) { isShown = true }
        }
        .onDisappear { NPCVoice.shared.stop(message) }
    }

    private func finish() {
        if isTyping { typing.finish(line) }
    }

    private func close() {
        guard isShown else { return }
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            isShown = false
        } completion: {
            withTransaction(.keeperTalk) { dismiss() }
        }
    }
}
