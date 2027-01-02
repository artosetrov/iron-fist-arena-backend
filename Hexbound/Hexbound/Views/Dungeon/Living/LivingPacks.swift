import SwiftUI

// MARK: - Worlds that come later

/// A world's paintings, music and sounds are about 25 MB. Training Camp is in
/// the app, and so is every world's theme (the map plays it with the dungeon's
/// card); the others are On-Demand Resources, like the art of the late bosses
/// (`BossArtPacks`). A pack is fetched ahead of time, for the dungeon the hero
/// is in and near its end for the next one, so the door is open when he comes.
/// If it is not, `LivingDoorView` shows how far it is; without a network the
/// old dungeon screens take over.
@MainActor @Observable
final class LivingPacks {
    static let shared = LivingPacks()

    enum State: Equatable {
        /// Nobody has asked for it yet.
        case unknown
        /// On its way, 0…1.
        case coming(Double)
        case here
        /// Offline or no space.
        case failed
    }

    private var states: [String: State] = [:]
    /// Held for the session: the system may delete a pack once its request ends.
    @ObservationIgnored private var requests: [String: NSBundleResourceRequest] = [:]
    @ObservationIgnored private var watches: [String: NSKeyValueObservation] = [:]

    /// The worlds inside the app itself; the same list is in `scripts/living_worlds_art.py`.
    private static let inTheApp: Set = ["training_camp"]
    /// So many slain, and the next dungeon is fetched too.
    private static let nearTheEnd = 6

    func state(of dungeonId: String) -> State {
        Self.inTheApp.contains(dungeonId) ? .here : states[dungeonId] ?? .unknown
    }

    /// Asks for a world's art. Free when it is here or on its way.
    func fetch(_ dungeonId: String, isUrgent: Bool) {
        guard LivingWorlds.isReady(dungeonId), state(of: dungeonId) != .here else { return }
        let priority = isUrgent ? NSBundleResourceRequestLoadingPriorityUrgent : 0.4
        if let request = requests[dungeonId] {
            request.loadingPriority = max(request.loadingPriority, priority)
            return
        }
        let request = NSBundleResourceRequest(tags: [Self.tag(of: dungeonId)])
        request.loadingPriority = priority
        requests[dungeonId] = request
        states[dungeonId] = .coming(0)
        // Both answers come on threads of their own, and the request type is not Sendable.
        watches[dungeonId] = request.progress.observe(\.fractionCompleted) { [weak self] progress, _ in
            let part = progress.fractionCompleted
            Task { @MainActor in self?.moved(dungeonId, to: part) }
        }
        request.beginAccessingResources { [weak self] error in
            let reason = error?.localizedDescription
            Task { @MainActor in self?.ended(dungeonId, reason: reason) }
        }
    }

    /// The dungeon the hero is in, and the one after it when he is nearly through.
    func fetchAhead(_ dungeons: [DungeonInfo], progress: [String: Int]) {
        guard let index = dungeons.firstIndex(where: { (progress[$0.id] ?? 0) < $0.totalBosses }) else { return }
        fetch(dungeons[index].id, isUrgent: false)
        if (progress[dungeons[index].id] ?? 0) >= Self.nearTheEnd, let next = dungeons[safe: index + 1] {
            fetch(next.id, isUrgent: false)
        }
    }

    private static func tag(of dungeonId: String) -> String { "world-\(LivingWorlds.art(of: dungeonId))" }

    private func moved(_ dungeonId: String, to part: Double) {
        guard case .coming(let before) = states[dungeonId], part > before else { return }
        states[dungeonId] = .coming(part)
    }

    private func ended(_ dungeonId: String, reason: String?) {
        watches[dungeonId] = nil
        if let reason {
            #if DEBUG
            print("[LivingPacks] \(dungeonId): \(reason)")
            #endif
            requests[dungeonId] = nil
            states[dungeonId] = .failed
        } else {
            // A world the hero walks through stays before other packs.
            Bundle.main.setPreservationPriority(0.8, forTags: [Self.tag(of: dungeonId)])
            states[dungeonId] = .here
        }
    }
}

// MARK: - The door

/// The world is not on this phone yet: its painting, coming slowly closer, and
/// how much of the way is open. The old dungeon screens are one tap away.
struct LivingDoorView: View {
    let dungeonId: String
    let onOldWay: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picture: UIImage?
    @State private var isNear = false
    /// A door that opens at once needs no words.
    @State private var isLate = false

    private var part: Double {
        if case .coming(let part) = LivingPacks.shared.state(of: dungeonId) { part } else { 0 }
    }

    private var name: String { cache.dungeonList.first { $0.id == dungeonId }?.name ?? "" }

    var body: some View {
        ZStack(alignment: .bottom) {
            painting
            if isLate { words.transition(.opacity) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DarkFantasyTheme.livingDark)
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) { back }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task {
            LivingPacks.shared.fetch(dungeonId, isUrgent: true)
            let art = LivingWorlds.art(of: dungeonId)
            picture = await Task.detached(priority: .userInitiated) {
                NSDataAsset(name: "lw-\(art)-door").flatMap { UIImage(data: $0.data)?.preparingForDisplay() }
            }.value
            withAnimation(.easeOut(duration: MotionConstants.reward)) { isLate = true }
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 24)) { isNear = true }
        }
    }

    private var painting: some View {
        Color.clear
            .overlay {
                if let picture {
                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(isNear ? 1.22 : 1.02, anchor: UnitPoint(x: 0.5, y: 0.35))
                        .opacity(isLate ? 1 : 0)
                }
            }
            .clipped()
            .overlay {
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.55), location: 0),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.1), location: 0.25),
                    .init(color: DarkFantasyTheme.livingDark.opacity(0.35), location: 0.6),
                    .init(color: DarkFantasyTheme.livingDark, location: 0.92),
                ], startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(name)
                .font(DarkFantasyTheme.bossNameHero)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityAddTraits(.isHeader)
            Text(tr("The way down opens", "Путь вниз открыт"))
                .font(DarkFantasyTheme.body.italic())
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
            ForgedProgressBar(fraction: part)
                .frame(maxWidth: 300)
                .animation(.easeOut(duration: MotionConstants.reward), value: part)
                .padding(.top, LayoutConstants.spaceXS)
                .accessibilityElement()
                .accessibilityLabel("The way down opens")
                .accessibilityValue("\(Int(part * 100)) percent")
            Button(tr("Take the old road", "Идти старой дорогой"), action: onOldWay)
                .buttonStyle(.secondary)
                .frame(maxWidth: 300)
                .padding(.top, LayoutConstants.spaceMD)
        }
        .subtleShadow()
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.space2XL)
    }

    private var back: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        } label: {
            Image("ui-back-gold").resizable().scaledToFit().frame(width: 24, height: 21)
        }
        .buttonStyle(.forgedIcon(.round, size: 48))
        .accessibilityLabel("Leave the dungeon")
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceXS)
    }
}
