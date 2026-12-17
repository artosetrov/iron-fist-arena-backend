import SwiftUI

// MARK: - NPC Speech Bubble

/// A speech bubble with NPC avatar, name, and dialog text for the tutorial screen.
/// Different from `NPCGuideWidget` (which is a bottom-pinned bar with dismiss/skip).
/// This is an inline, non-dismissable dialog bubble used within the TutorialView layout.
struct NPCSpeechBubble: View {
    let npcName: String
    let message: String
    /// Round avatar; a voiced line uses its speaker's face instead.
    var npcImageName: String? = NPCSpeaker.tavern.face
    var npcFallbackIcon: String = "person.crop.circle.fill"
    var messageId: AnyHashable? = nil
    var typewriterEnabled: Bool = true
    var typewriterSpeed: Double = 0.03

    @State private var typewriterText: String = ""
    @State private var typewriterTask: Task<Void, Never>?

    /// One face per voice — the speaker of a recorded line wins.
    private var avatarName: String? {
        if let speaker = NPCVoice.shared.speaker(for: message),
           UIImage(named: speaker.face) != nil {
            return speaker.face
        }
        return npcImageName
    }

    var body: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            // NPC Avatar
            npcAvatar

            // Dialog — the name is on the frame's nameplate (NPCForgedFrame).
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                ZStack(alignment: .topLeading) {
                    // Hidden full text — reserves layout height so bubble doesn't grow
                    Text(message)
                        .font(.custom("Inter-Regular", size: 18))
                        .foregroundStyle(DarkFantasyTheme.npcSpeechText)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(typewriterEnabled ? 0 : 1)

                    if typewriterEnabled {
                        Text(typewriterText)
                            .font(.custom("Inter-Regular", size: 18))
                            .foregroundStyle(DarkFantasyTheme.npcSpeechText)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .id(messageId)
                .transition(.opacity)
                .task(id: message) {
                    NPCVoice.shared.speak(message)
                }
                .onAppear {
                    if typewriterEnabled { startTypewriter() }
                }
                .onChange(of: message) { _, _ in
                    if typewriterEnabled { startTypewriter() }
                }
                .onDisappear {
                    typewriterTask?.cancel()
                    typewriterTask = nil
                    NPCVoice.shared.stop(message)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Forged iron frame (2026-12-17), as on NPCGuideWidget; the nameplate
        // sits over the text column, right of the round face.
        .npcForgedFrame(
            name: npcName,
            accent: speakerAccent,
            plateLeading: LayoutConstants.npcFramePadH + LayoutConstants.icon2XL + LayoutConstants.spaceSM
        )
        // Room for the half of the nameplate above the frame.
        .padding(.top, LayoutConstants.npcFramePlateHeight / 2)
    }

    /// The nameplate gem: the speaker's colour, gold if the face is no `NPCSpeaker`.
    private var speakerAccent: Color {
        guard let name = avatarName, let speaker = NPCSpeaker(assetName: name) else {
            return DarkFantasyTheme.gold
        }
        return speaker.accent
    }

    // MARK: - Typewriter

    private func startTypewriter() {
        typewriterText = ""
        let chars = Array(message)
        let speed = typewriterSpeed
        typewriterTask?.cancel()
        typewriterTask = Task { @MainActor in
            for char in chars {
                try? await Task.sleep(for: .seconds(speed))
                guard !Task.isCancelled else { return }
                typewriterText.append(char)
            }
        }
    }

    // MARK: - NPC Avatar

    @ViewBuilder
    private var npcAvatar: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [DarkFantasyTheme.bgTertiary, DarkFantasyTheme.bgSecondary],
                        center: .center,
                        startRadius: 0,
                        endRadius: 24
                    )
                )

            Circle()
                .stroke(DarkFantasyTheme.npcFrameBronze, lineWidth: 2)

            if let imageName = avatarName, UIImage(named: imageName) != nil {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
                    .clipShape(Circle())
            } else {
                GameGlyph(npcFallbackIcon)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .frame(width: LayoutConstants.icon2XL, height: LayoutConstants.icon2XL)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 4, y: 2)
    }
}
