import SwiftUI

// MARK: - Unified NPC Guide Widget

/// Single reusable NPC guide widget for ALL screens: shop, arena, tutorials, dungeon, etc.
/// Replaces both `MerchantStripView` and `TutorialTooltipView` with one consistent component.
///
/// Layout (ZStack), in the one bubble of `NPCSpeech.swift`:
///   [NPC portrait]          ⟨NAME⟩          ← the gold tab on the top edge
/// ┌────/\─────────────────────────────(✕)┐  ← tail to the portrait, close stud
/// │  Heading (a step's title, optional)     │
/// │  Message, typed as it is said…          │
/// │                  [Skip all]  [Continue]  │
/// └───────────── ◆ ◇ ◇ ────────────────────┘  ← step rivets (optional)
///   NPC portrait peeks out from the top-left, behind the bubble.
///
/// Avatar modes:
/// - Static asset: pass `npcImageName` (e.g. `NPCSpeaker.merchant.portrait`).
///   A voiced line overrides it with its speaker's portrait, so the face
///   always matches the voice.
/// - Player character: pass `avatarSkinKey` + `avatarClass` to use `AvatarImageView`
@MainActor
struct NPCGuideWidget: View {
    // MARK: - Required
    /// Who speaks: the name on the gold tab. A trade the voices are filed under ("Arena
    /// Master") is shown as the person's own name (`NPCSpeaker.name`).
    let npcTitle: String
    let onDismiss: () -> Void

    // MARK: - Avatar (provide ONE mode)
    /// Static NPC image asset name (e.g. `NPCSpeaker.arena.portrait`)
    var npcImageName: String? = nil
    /// Player character avatar — skinKey + class for AvatarImageView
    var avatarSkinKey: String? = nil
    var avatarClass: CharacterClass? = nil

    // MARK: - Content (provide ONE)
    /// Attributed text (for shop tips with colored segments)
    var attributedMessage: AttributedString? = nil
    /// The English of `attributedMessage`: its voice is filed under it.
    var attributedSpoken: String? = nil
    /// Plain text (for tutorials / simple messages)
    var plainMessage: String? = nil
    /// A step's title, first line inside the frame ("Explore the City");
    /// the speaker's name stays on the nameplate.
    var heading: String? = nil

    // MARK: - Optional Actions
    /// Tap the card body (e.g. cycle to next tip)
    var onTapCard: (() -> Void)? = nil
    /// "Skip all tips" button (tutorial mode)
    var onSkipAll: (() -> Void)? = nil
    /// "Continue" button (tutorial mode)
    var onContinue: (() -> Void)? = nil
    /// "Don't show again" button (contextual hint mode — dismisses only this hint, not all)
    var onDontShowAgain: (() -> Void)? = nil

    // MARK: - Optional CTA Button
    /// Custom CTA button text (e.g. "Go to Shop")
    var ctaLabel: String? = nil
    /// Custom CTA action
    var onCTA: (() -> Void)? = nil

    // MARK: - Wheel Mode (Fortune Wheel custom content)
    /// Custom content builder replacing message + actions (e.g. wager section)
    /// When provided, plainMessage/attributedMessage/actions are ignored.
    var wheelContent: AnyView? = nil

    // MARK: - Customization
    /// SF Symbol fallback when NPC image asset is missing
    var npcFallbackIcon: String = "person.crop.circle.fill"
    /// Custom avatar size override (default: LayoutConstants.npcAvatarSize)
    var customAvatarSize: CGFloat? = nil
    /// Custom avatar vertical offset override (default: LayoutConstants.npcAvatarOffset).
    /// NOTE: ignored when `overlapCardPx` is provided (new positioning mode).
    var customAvatarOffset: CGFloat? = nil
    /// How many pixels the avatar overlaps into the speech card from its top edge.
    /// When set (default: 8), the avatar is rendered as a background of the speech
    /// card — layered BEHIND the card — with offset so only `overlapCardPx` bottom
    /// pixels sit inside the card region (hidden). Pass nil to use legacy ZStack
    /// mode with `customAvatarOffset` from ZStack bottom.
    var overlapCardPx: CGFloat? = 8
    /// Unique ID for message transition animation
    var messageId: AnyHashable? = nil
    /// Which tip or step this is: rivets on the frame's bottom edge (none below 2).
    var steps: NPCFrameSteps? = nil

    // MARK: - State
    @State private var avatarBounce = false
    @State private var typing = NPCTyping()
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    /// Whether to use the player's dynamic avatar (AvatarImageView) instead of a static NPC image
    private var usesPlayerAvatar: Bool {
        avatarSkinKey != nil && avatarClass != nil
    }

    /// What is typed: plain words or the shop's coloured tips.
    private var line: NPCLine {
        if let attributedMessage {
            return NPCLine(text: attributedMessage, spoken: [attributedSpoken ?? String(attributedMessage.characters)], language: language)
        }
        return NPCLine.said(plainMessage ?? "", in: language)
    }

    private var isTyping: Bool { wheelContent == nil && typing.isBusy(with: line) }

    /// The tab: his own name, or what the call site passed.
    private var shownName: String { language.city(NPCSpeaker(npcName: npcTitle)?.name ?? npcTitle) }

    /// The line this NPC is saying, for voice-over (plain or attributed text).
    private var spokenText: String? {
        if let plainMessage, !plainMessage.isEmpty { return plainMessage }
        if let attributedMessage { return attributedSpoken ?? String(attributedMessage.characters) }
        return nil
    }

    /// One face per voice: a recorded line shows the portrait of whoever
    /// voices it; silent lines fall back to the image the call site passed.
    private var portraitName: String? {
        if let spokenText, let speaker = NPCVoice.shared.speaker(for: spokenText),
           UIImage(named: speaker.portrait) != nil {
            return speaker.portrait
        }
        return npcImageName
    }

    /// The close stud; none in Wheel state (per Figma State=Wheel has no dismiss).
    private var closeAction: (() -> Void)? {
        wheelContent == nil ? onDismiss : nil
    }

    var body: some View {
        // Full mode: gradient overlay + peek-behind NPC avatar.
        // Used for every NPC coach presentation (onboarding, fortune wheel,
        // arena master, shop merchant, hub, contextual hints).
        ZStack(alignment: .bottomLeading) {
            // Layer 0: dark-to-transparent fade behind the whole widget
            LinearGradient(
                colors: [
                    Color.clear,
                    DarkFantasyTheme.bgAbyss.opacity(0.6),
                    DarkFantasyTheme.bgAbyss.opacity(0.9)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            // Out to the screen's edges: the widget sits inside the overlay's
            // side padding, and the fade stopped 16 pt short of each side, a
            // darker box over the city (Art, 2026-12-23).
            .padding(.horizontal, -LayoutConstants.npcOuterPadding)
            .padding(.bottom, -LayoutConstants.npcOuterPadding)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)

            if let overlap = overlapCardPx {
                // New mode: avatar lives in speech card's .background — rendered
                // BEHIND the card. With offset(y: -(size - overlap)), the avatar
                // visually extends upward, and only `overlap` px of its bottom
                // sits inside the card region (hidden behind the card).
                speechCard
                    .background(alignment: .topLeading) {
                        let size = customAvatarSize ?? LayoutConstants.npcAvatarSize
                        HStack {
                            npcAvatar
                                .offset(y: -(size - overlap))
                            Spacer()
                        }
                    }
            } else {
                // Legacy mode: avatar offset from ZStack bottom
                // Layer 1 (back): NPC/player image, bottom-left, peeks above card
                HStack(alignment: .bottom) {
                    npcAvatar
                        .offset(y: customAvatarOffset ?? LayoutConstants.npcAvatarOffset)
                    Spacer()
                }

                // Layer 2 (front): speech card widget
                speechCard
            }
        }
        // NPC voice-over: re-fires when the line changes (tip cycling,
        // wheel results). Lines without a recording stay silent.
        .task(id: spokenText) {
            if let spokenText { NPCVoice.shared.speak(spokenText, in: language) }
        }
        .onDisappear {
            NPCVoice.shared.stop(spokenText)
        }
    }

    // MARK: - Speech Card

    @ViewBuilder
    private var speechCard: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            // The speaker's name is on the bubble's tab and the close stud
            // sits in its corner; a step's title leads the text.
            if let heading, wheelContent == nil {
                Text(language.city(heading))
                    .font(language.sectionFont)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, LayoutConstants.spaceXL)
                    .accessibilityAddTraits(.isHeader)
            }

            if let wheel = wheelContent {
                // Wheel mode: custom content replaces message + actions
                // Figma: State=Wheel → Wager Section
                wheel
            } else {
                // Standard mode: message + optional CTA + optional actions
                // Figma: State=Full → Message + Actions

                NPCSpokenLine(line: line, typing: typing)
                    // The first line keeps clear of the close stud.
                    .padding(.trailing, heading == nil ? LayoutConstants.spaceLG : 0)
                    .id(messageId)

                // Optional CTA button (e.g. "Go to Shop"): it has its room from the
                // start and waits until he has finished.
                if let label = ctaLabel, let action = onCTA {
                    Button {
                        action()
                    } label: {
                        Text(label)
                    }
                    .buttonStyle(.compactPrimary)
                    .opacity(isTyping ? 0 : 1)
                    .allowsHitTesting(!isTyping)
                    .accessibilityHidden(isTyping)
                    .animation(.easeOut(duration: MotionConstants.fast), value: isTyping)
                }

                // Optional action row (tutorial mode)
                // Figma: Actions → "Skip all" (textTertiary) + Continue (Wager Button/Selected)
                if onSkipAll != nil || onContinue != nil {
                    actionRow
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .npcBubble(name: shownName, tail: wheelContent == nil ? .top(LayoutConstants.touchMin * 1.6) : .none,
                   steps: steps, onClose: closeAction)
        .contentShape(Rectangle())
        // Prevent card height from animating when content changes (CTA appears, text loads)
        .transaction { t in t.animation = nil }
        // A tap first lets him finish.
        .onTapGesture {
            if isTyping {
                typing.finish(line)
            } else {
                onTapCard?()
            }
        }
    }

    // MARK: - Action Row (Skip all + Continue / Don't show again)

    @ViewBuilder
    private var actionRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Spacer()

            if let skipAll = onSkipAll {
                Button {
                    skipAll()
                } label: {
                    Text(tr("Skip all", "Пропустить всё"))
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
            }

            if let dontShow = onDontShowAgain {
                Button {
                    dontShow()
                } label: {
                    Text(tr("Don't show again", "Больше не показывать"))
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
            }

            if let continueAction = onContinue {
                Button {
                    continueAction()
                } label: {
                    Text(tr("Continue", "Дальше"))
                }
                .buttonStyle(.compactPrimary)
            }
        }
    }

    // MARK: - NPC Avatar

    @ViewBuilder
    private var npcAvatar: some View {
        Button {
            avatarBounce = true
            onTapCard?()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                avatarBounce = false
            }
        } label: {
            Group {
                if usesPlayerAvatar {
                    // Dynamic player character avatar — no circle clip, peeks out like static NPCs
                    AvatarImageView(
                        skinKey: avatarSkinKey,
                        characterClass: avatarClass ?? .warrior,
                        size: customAvatarSize ?? LayoutConstants.npcAvatarSize
                    )
                } else if let imageName = portraitName, UIImage(named: imageName) != nil {
                    // Static NPC asset image
                    Image(imageName)
                        .resizable()
                        .scaledToFit()
                } else {
                    // Fallback: themed circle with icon
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [DarkFantasyTheme.bgTertiary, DarkFantasyTheme.bgSecondary],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 30
                                )
                            )
                            .overlay(
                                Circle()
                                    .stroke(DarkFantasyTheme.gold.opacity(0.5), lineWidth: 2)
                            )
                        GameGlyph(npcFallbackIcon)
                            .font(DarkFantasyTheme.title)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                    .frame(width: 60, height: 60)
                }
            }
            .frame(
                width: customAvatarSize ?? LayoutConstants.npcAvatarSize,
                height: customAvatarSize ?? LayoutConstants.npcAvatarSize
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 8, y: 2)
        }
        .buttonStyle(.scalePress)
        .accessibilityLabel("Guide portrait")
        .accessibilityHint("Double tap for another tip")
    }
}

// MARK: - NPC Mini Button (Collapsed State)

/// Floating circular NPC avatar button shown when the guide widget is collapsed.
/// Supports both static NPC image and dynamic player avatar.
struct NPCMiniButton: View {
    /// Static NPC image name — a round crop, e.g. `NPCSpeaker.merchant.face`
    var npcImageName: String? = nil
    /// Player character avatar — skinKey + class for AvatarImageView
    var avatarSkinKey: String? = nil
    var avatarClass: CharacterClass? = nil

    let onTap: () -> Void

    @State private var bouncing = false

    private var usesPlayerAvatar: Bool {
        avatarSkinKey != nil && avatarClass != nil
    }

    var body: some View {
        Button(action: onTap) {
            Group {
                if usesPlayerAvatar {
                    AvatarImageView(
                        skinKey: avatarSkinKey,
                        characterClass: avatarClass ?? .warrior,
                        size: LayoutConstants.touchComfortable
                    )
                } else if let imageName = npcImageName, UIImage(named: imageName) != nil {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    GameGlyph("person.crop.circle.fill")
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            .frame(
                width: LayoutConstants.touchComfortable,
                height: LayoutConstants.touchComfortable
            )
            .clipShape(Circle())
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [DarkFantasyTheme.bgCardGradientStart, DarkFantasyTheme.bgTertiary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                Circle()
                    .stroke(DarkFantasyTheme.borderOrnament, lineWidth: 3)
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 8, y: 2)
            .shadow(color: DarkFantasyTheme.goldGlow.opacity(0.5), radius: 10)
        }
        .buttonStyle(.plain)
        .offset(y: bouncing ? -3 : 0)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.5)
                .repeatForever(autoreverses: true)
            ) {
                bouncing = true
            }
        }
        .accessibilityLabel("Open guide")
    }
}
