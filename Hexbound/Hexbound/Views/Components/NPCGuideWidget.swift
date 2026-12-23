import SwiftUI

// MARK: - Unified NPC Guide Widget

/// Single reusable NPC guide widget for ALL screens: shop, arena, tutorials, dungeon, etc.
/// Replaces both `MerchantStripView` and `TutorialTooltipView` with one consistent component.
///
/// Layout (ZStack), in the forged iron frame (`NPCForgedFrame`, 2026-12-17):
///   [NPC portrait]  ⟨◆ NAME⟩                 ← nameplate on the top edge
/// ┌◤───────────────────────────────────────(✕)◥┐  ← chest caps, close stud
/// │  Heading (a step's title, optional)         │
/// │  Message text here...                       │
/// │                    [Skip all]  [Continue]   │
/// └◣──────────────── ◆ ◇ ◇ ──────────────────◢┘  ← step rivets (optional)
///   NPC portrait peeks out from the top-left, behind the frame.
///
/// Avatar modes:
/// - Static asset: pass `npcImageName` (e.g. `NPCSpeaker.merchant.portrait`).
///   A voiced line overrides it with its speaker's portrait, so the face
///   always matches the voice.
/// - Player character: pass `avatarSkinKey` + `avatarClass` to use `AvatarImageView`
@MainActor
struct NPCGuideWidget: View {
    // MARK: - Required
    /// Who speaks: the name on the forged nameplate (e.g. "Merchant", "Grothmund").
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
    /// Enable typewriter text animation (characters appear one by one)
    var typewriterEnabled: Bool = true
    /// Speed of typewriter animation (seconds per character)
    var typewriterSpeed: Double = 0.03

    // MARK: - State
    @State private var avatarBounce = false
    @State private var typewriterText: String = ""
    @State private var typewriterTask: Task<Void, Never>?
    @State private var typewriterDone = false

    /// Whether to use the player's dynamic avatar (AvatarImageView) instead of a static NPC image
    private var usesPlayerAvatar: Bool {
        avatarSkinKey != nil && avatarClass != nil
    }

    /// Typewriter only runs for plain text — attributed strings render immediately.
    private var typewriterRunnable: Bool {
        typewriterEnabled && plainMessage?.isEmpty == false
    }

    /// The line this NPC is saying, for voice-over (plain or attributed text).
    private var spokenText: String? {
        if let plainMessage, !plainMessage.isEmpty { return plainMessage }
        if let attributedMessage { return String(attributedMessage.characters) }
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

    /// The nameplate gem: the speaker's colour; gold for the player's own avatar
    /// or a portrait that is no `NPCSpeaker`.
    private var speakerAccent: Color {
        guard !usesPlayerAvatar, let name = portraitName, let speaker = NPCSpeaker(assetName: name) else {
            return DarkFantasyTheme.gold
        }
        return speaker.accent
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
            if let spokenText { NPCVoice.shared.speak(spokenText) }
        }
        .onDisappear {
            NPCVoice.shared.stop(spokenText)
            typewriterTask?.cancel()
            typewriterTask = nil
        }
    }

    // MARK: - Speech Card

    @ViewBuilder
    private var speechCard: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            // The speaker's name is on the frame's nameplate and the close stud
            // sits in its corner (NPCForgedFrame); a step's title leads the text.
            if let heading, wheelContent == nil {
                Text(heading)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, LayoutConstants.npcFrameStud)
                    .accessibilityAddTraits(.isHeader)
            }

            if let wheel = wheelContent {
                // Wheel mode: custom content replaces message + actions
                // Figma: State=Wheel → Wager Section
                wheel
            } else {
                // Standard mode: message + optional CTA + optional actions
                // Figma: State=Full → Message + Actions

                // Message text (with optional typewriter animation)
                // Full text is always rendered (hidden when typewriter active) to reserve layout height,
                // preventing the widget from growing as characters appear.
                ZStack(alignment: .topLeading) {
                    // Hidden full text — reserves the final height
                    Group {
                        if let attributed = attributedMessage {
                            Text(attributed)
                        } else if let plain = plainMessage {
                            Text(plain)
                        }
                    }
                    .font(.custom("Inter-Regular", size: 18))
                    .foregroundStyle(DarkFantasyTheme.npcSpeechText)
                    .lineSpacing(LayoutConstants.spaceXS)
                    // No line limit: tips used to end in "…" with no way to read the rest (QA 2026-12-16).
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(typewriterRunnable ? 0 : 1)

                    // Visible typewriter text — overlaid on top
                    if typewriterRunnable {
                        Text(typewriterText)
                            .font(.custom("Inter-Regular", size: 18))
                            .foregroundStyle(DarkFantasyTheme.npcSpeechText)
                            .lineSpacing(LayoutConstants.spaceXS)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                // The first line keeps clear of the close stud.
                .padding(.trailing, heading == nil ? LayoutConstants.npcFrameStud : 0)
                .id(messageId)
                .transition(.opacity)
                // Tap the text to finish the typewriter at once.
                .contentShape(Rectangle())
                .onTapGesture {
                    guard typewriterRunnable, !typewriterDone else { return }
                    typewriterTask?.cancel()
                    typewriterText = plainMessage ?? ""
                    withAnimation(MotionConstants.smooth) { typewriterDone = true }
                }
                .onAppear {
                    if typewriterRunnable {
                        startTypewriter()
                    }
                }
                // Restart on every new message. The old per-element onDisappear could
                // cancel the NEW step's typewriter during the cross-fade, leaving the
                // previous step's body on screen (QA: tour titles changed, body didn't).
                .onChange(of: plainMessage) { _, _ in
                    if typewriterRunnable { startTypewriter() }
                }

                // Optional CTA button (e.g. "Go to Shop")
                if let label = ctaLabel, let action = onCTA, (!typewriterRunnable || typewriterDone) {
                    Button {
                        action()
                    } label: {
                        Text(label)
                    }
                    .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
                    .transition(.opacity)
                }

                // Optional action row (tutorial mode)
                // Figma: Actions → "Skip all" (textTertiary) + Continue (Wager Button/Selected)
                if onSkipAll != nil || onContinue != nil {
                    actionRow
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Forged iron frame (2026-12-17, Art's pick A): nameplate right of the
        // peeking portrait, close stud (none in Wheel state, per Figma), step rivets.
        .npcForgedFrame(
            name: npcTitle,
            accent: speakerAccent,
            plateLeading: LayoutConstants.npcFramePlateClearPortrait,
            onClose: closeAction,
            steps: steps
        )
        .contentShape(RoundedRectangle(cornerRadius: LayoutConstants.npcFrameRadius))
        // Prevent card height from animating when content changes (CTA appears, text loads)
        .transaction { t in t.animation = nil }
        .onTapGesture {
            onTapCard?()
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
                    Text("Skip all")
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
            }

            if let dontShow = onDontShowAgain {
                Button {
                    dontShow()
                } label: {
                    Text("Don't show again")
                }
                .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
            }

            if let continueAction = onContinue {
                Button {
                    continueAction()
                } label: {
                    Text("Continue")
                }
                .buttonStyle(.compactPrimary)
            }
        }
    }

    // MARK: - Typewriter Animation

    private func startTypewriter() {
        let fullText = plainMessage ?? ""
        guard !fullText.isEmpty else { return }
        typewriterText = ""
        typewriterDone = false
        let chars = Array(fullText)
        let speed = typewriterSpeed
        typewriterTask?.cancel()
        typewriterTask = Task { @MainActor in
            for char in chars {
                try? await Task.sleep(for: .seconds(speed))
                guard !Task.isCancelled else { return }
                typewriterText.append(char)
            }
            withAnimation(MotionConstants.smooth) {
                typewriterDone = true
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
                    Image(systemName: "person.crop.circle.fill")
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

// MARK: - NPC Forged Frame (2026-12-17)

/// Which tip or step a speaking NPC is on: rivets on the frame's bottom edge.
struct NPCFrameSteps: Equatable {
    let index: Int
    let count: Int
    /// For VoiceOver: "Tip 2 of 4", "Step 1 of 3".
    var noun: String = "Step"
}

/// The iron frame NPCs speak from: direction A of the NPC frame canvas
/// (https://claude.ai/artifact/PW4iPbjK2DDuQgdTC8NHU7), Art's pick 2026-12-17.
/// The medallion header's iron and bronze, chest-corner caps with a rivet each,
/// a gold hairline inside the rim, the speaker's name on a forged plate across
/// the top edge with a gem in their colour, an iron stud to close, and rivets
/// on the bottom edge for the tip or step. It pads its content itself.
struct NPCForgedFrame: ViewModifier {
    /// Name on the plate; nil draws no plate.
    var name: String?
    var accent: Color = DarkFantasyTheme.gold
    /// The plate's leading edge when it fits; it slides left to stay off the stud.
    var plateLeading: CGFloat = LayoutConstants.npcFramePadH
    /// Close stud in the top-trailing corner; nil draws none.
    var onClose: (() -> Void)? = nil
    var closeLabel: String = "Dismiss guide"
    var steps: NPCFrameSteps? = nil

    private var radius: CGFloat { LayoutConstants.npcFrameRadius }

    func body(content: Content) -> some View {
        content
            .padding(.top, name == nil ? LayoutConstants.npcFramePadTopBare : LayoutConstants.npcFramePadTop)
            .padding(.horizontal, LayoutConstants.npcFramePadH)
            .padding(.bottom, showsSteps ? LayoutConstants.npcFramePadBottom : LayoutConstants.npcFramePadTopBare)
            .background { plate }
            .overlay { rim }
            .overlay { corners }
            .overlay(alignment: .bottom) { stepRivets }
            .overlay(alignment: .top) { nameplateRow }
            .overlay(alignment: .topTrailing) { closeStud }
            .compositingGroup()
            .shadow(color: DarkFantasyTheme.gold.opacity(0.08), radius: 12)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 16, y: 14)
    }

    // MARK: Plate and rim

    private var plate: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(DarkFantasyTheme.npcFrameFill)
            .overlay(
                // Hammered sheen from the top-left.
                RoundedRectangle(cornerRadius: radius)
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.npcFrameSheen.opacity(0.08), .clear],
                        center: UnitPoint(x: 0.18, y: 0),
                        startRadius: 0,
                        endRadius: 220
                    ))
            )
    }

    private var rim: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius + 1)
                .stroke(DarkFantasyTheme.npcFrameEdge, lineWidth: 1)
                .padding(-1)
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(DarkFantasyTheme.medallionChipBorder, lineWidth: 2)
            // The lit top edge of the plate.
            Rectangle()
                .fill(DarkFantasyTheme.medallionParchment.opacity(0.08))
                .frame(height: 1)
                .padding(.horizontal, radius)
                .padding(.top, 2)
                .frame(maxHeight: .infinity, alignment: .top)
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .strokeBorder(DarkFantasyTheme.gold.opacity(0.3), lineWidth: 1)
                .padding(5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Corner caps

    private var corners: some View {
        ZStack {
            cornerCap
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            cornerCap
                .scaleEffect(x: -1, y: 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            cornerCap
                .scaleEffect(x: 1, y: -1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            cornerCap
                .scaleEffect(x: -1, y: -1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        // The caps sit over the rim.
        .padding(-2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A top-leading cap; the others are mirrors of it, lit at their own corner.
    private var cornerCap: some View {
        ZStack(alignment: .topLeading) {
            NPCFrameCornerCap(radius: radius)
                .fill(LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.npcFrameBronze, location: 0),
                        .init(color: DarkFantasyTheme.medallionRim, location: 0.3),
                        .init(color: DarkFantasyTheme.medallionIronTrack, location: 0.7),
                        .init(color: DarkFantasyTheme.npcFrameCapDark, location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            NPCFrameRivet()
                .frame(width: LayoutConstants.spaceSM, height: LayoutConstants.spaceSM)
                .offset(x: 5, y: 5)
        }
        .frame(width: LayoutConstants.npcFrameCap, height: LayoutConstants.npcFrameCap)
    }

    // MARK: Nameplate

    @ViewBuilder
    private var nameplateRow: some View {
        if let name {
            NPCNameplatePlacement(
                leading: plateLeading,
                trailingClear: onClose == nil ? LayoutConstants.npcFramePadH : LayoutConstants.npcFrameStudTrailingClear
            ) {
                NPCNameplate(name: name, accent: accent)
            }
            // Straddles the top edge.
            .offset(y: -LayoutConstants.npcFramePlateHeight / 2)
        }
    }

    // MARK: Close stud

    @ViewBuilder
    private var closeStud: some View {
        if let onClose {
            Button(action: onClose) {
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [DarkFantasyTheme.medallionChipBorder, DarkFantasyTheme.npcFrameCapDark],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 0,
                            endRadius: LayoutConstants.npcFrameStud * 0.7
                        ))
                    Circle()
                        .strokeBorder(DarkFantasyTheme.medallionRim, lineWidth: 1)
                    NPCFrameXMark()
                        .stroke(DarkFantasyTheme.medallionParchmentDim, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 9, height: 9)
                }
                .frame(width: LayoutConstants.npcFrameStud, height: LayoutConstants.npcFrameStud)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1, y: 1)
                // 48 pt to tap.
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeLabel)
            // The stud 16 pt from the top and 14 pt from the trailing edge.
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.trailing, 6)
        }
    }

    // MARK: Step rivets

    private var showsSteps: Bool { (steps?.count ?? 0) > 1 }

    @ViewBuilder
    private var stepRivets: some View {
        if let steps, steps.count > 1 {
            HStack(spacing: LayoutConstants.spaceMS) {
                ForEach(0..<steps.count, id: \.self) { i in
                    let lit = i == steps.index
                    Rectangle()
                        .fill(lit ? DarkFantasyTheme.goldBright : DarkFantasyTheme.npcRivetDark)
                        .overlay(Rectangle().strokeBorder(lit ? Color.clear : DarkFantasyTheme.medallionRim, lineWidth: 1))
                        .frame(width: 9, height: 9)
                        .rotationEffect(.degrees(45))
                        .shadow(color: lit ? DarkFantasyTheme.goldBright.opacity(0.7) : Color.clear, radius: 4)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 13)
            // Cuts the rim behind the rivets.
            .background(DarkFantasyTheme.npcFrameBottom)
            .offset(y: 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(steps.noun) \(steps.index + 1) of \(steps.count)")
        }
    }
}

extension View {
    /// Wraps a speaking NPC's content in the forged iron frame (`NPCForgedFrame`).
    func npcForgedFrame(
        name: String?,
        accent: Color = DarkFantasyTheme.gold,
        plateLeading: CGFloat = LayoutConstants.npcFramePadH,
        onClose: (() -> Void)? = nil,
        closeLabel: String = "Dismiss guide",
        steps: NPCFrameSteps? = nil
    ) -> some View {
        modifier(NPCForgedFrame(
            name: name,
            accent: accent,
            plateLeading: plateLeading,
            onClose: onClose,
            closeLabel: closeLabel,
            steps: steps
        ))
    }

    /// The frame's materials without plate, caps or stud, for a host's short line
    /// by their head (minigame stage, shopkeeper header): iron fill, iron rim,
    /// gold hairline inside, in the given shape.
    func npcForgedPlate<S: Shape>(_ shape: S) -> some View {
        self
            .background(shape.fill(DarkFantasyTheme.npcFrameFill))
            .overlay(shape.stroke(DarkFantasyTheme.medallionChipBorder, lineWidth: 1.5))
            .overlay(
                shape
                    .stroke(DarkFantasyTheme.gold.opacity(0.3), lineWidth: 1)
                    .padding(3)
                    .allowsHitTesting(false)
            )
    }
}

/// The speaker's name on a forged plate with chamfered ends and a gem in their colour.
struct NPCNameplate: View {
    let name: String
    var accent: Color = DarkFantasyTheme.gold

    var body: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.npcGemHighlight, accent, DarkFantasyTheme.npcGemDeep],
                    center: UnitPoint(x: 0.35, y: 0.3),
                    startRadius: 0,
                    endRadius: 7
                ))
                .frame(width: LayoutConstants.spaceMS, height: LayoutConstants.spaceMS)
                .shadow(color: accent, radius: 4)
            Text(name)
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
        }
        .padding(.leading, 17)
        .padding(.trailing, 22)
        .frame(height: LayoutConstants.npcFramePlateHeight)
        .background(
            NPCNameplateShape()
                .fill(LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.medallionIronTrack, location: 0),
                        .init(color: DarkFantasyTheme.npcFrameCapDark, location: 0.55),
                        .init(color: DarkFantasyTheme.npcPlateDeep, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ))
        )
        .overlay(NPCNameplateShape().stroke(DarkFantasyTheme.npcFrameBronze, lineWidth: 1.5))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }
}

/// A plate with pointed (chamfered) ends.
struct NPCNameplateShape: Shape {
    var point: CGFloat = 12

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + point, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - point, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - point, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + point, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

/// A chest-corner cap: a triangle with its right angle, rounded, at the top-leading corner.
struct NPCFrameCornerCap: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + radius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

/// A domed rivet.
struct NPCFrameRivet: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(
                colors: [DarkFantasyTheme.npcRivetLight, DarkFantasyTheme.npcRivetMid, DarkFantasyTheme.npcRivetDark],
                center: UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                endRadius: 5
            ))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 0.5, y: 1)
    }
}

/// The ✕ on the close stud, drawn so it stays crisp at 9 pt.
struct NPCFrameXMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

/// Places the nameplate on the frame's top edge: `leading` from the leading
/// edge when it fits, else as far left as it must go to stay `trailingClear`
/// off the trailing edge (the close stud), never past the leading edge.
struct NPCNameplatePlacement: Layout {
    var leading: CGFloat
    var trailingClear: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let x = max(0, min(leading, bounds.width - trailingClear - size.width))
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY), proposal: .unspecified)
        }
    }
}

// MARK: - Speaker accents

extension NPCSpeaker {
    /// The speaker whose portrait or face this asset is (`npc-merchant`, `npc-merchant-face`).
    init?(assetName: String) {
        guard assetName.hasPrefix("npc-") else { return nil }
        var key = String(assetName.dropFirst(4))
        if key.hasSuffix("-face") { key = String(key.dropLast(5)) }
        self.init(rawValue: key)
    }

    /// The gem on their nameplate.
    var accent: Color {
        switch self {
        case .tavern: return DarkFantasyTheme.npcAccentTavern
        case .arena: return DarkFantasyTheme.npcAccentArena
        case .merchant: return DarkFantasyTheme.npcAccentMerchant
        case .sage: return DarkFantasyTheme.npcAccentSage
        case .healer: return DarkFantasyTheme.npcAccentHealer
        case .medic: return DarkFantasyTheme.npcAccentMedic
        case .smith: return DarkFantasyTheme.npcAccentSmith
        case .dungeon: return DarkFantasyTheme.npcAccentDungeon
        case .mine: return DarkFantasyTheme.npcAccentMine
        case .herald: return DarkFantasyTheme.npcAccentHerald
        case .chronicler: return DarkFantasyTheme.npcAccentChronicler
        case .finch: return DarkFantasyTheme.npcAccentFinch
        case .fortuna: return DarkFantasyTheme.npcAccentFortuna
        case .scavenger: return DarkFantasyTheme.npcAccentScavenger
        }
    }
}
