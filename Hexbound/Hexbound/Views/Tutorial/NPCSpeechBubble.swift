import SwiftUI

// MARK: - NPC Speech Bubble

/// A host's face and his remark beside it, inline in a page (Guild Hall, the quest sheet).
/// The words, the typing and the bubble are `NPCRemark`'s.
struct NPCSpeechBubble: View {
    let speaker: NPCSpeaker
    let message: String
    /// Off where another view has the voice.
    var isVoiced = true

    var body: some View {
        HStack(alignment: .bottom, spacing: LayoutConstants.npcBubbleTailOut) {
            Image(speaker.face)
                .resizable()
                .scaledToFill()
                .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                .background(DarkFantasyTheme.bgTertiary)
                .clipShape(Circle())
                .overlay { Circle().strokeBorder(DarkFantasyTheme.npcFrameBronze, lineWidth: 2) }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.4), radius: 4, y: 2)
                .accessibilityHidden(true)
            NPCRemark(name: speaker.name, line: NPCLine(message), tail: .leading(LayoutConstants.spaceSM), nameEdge: .trailing)
        }
        .task(id: message) {
            if isVoiced { NPCVoice.shared.speak(message) }
        }
        .onDisappear {
            if isVoiced { NPCVoice.shared.stop(message) }
        }
    }
}
