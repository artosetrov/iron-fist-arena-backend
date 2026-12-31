import SwiftUI

// MARK: - Words and buttons over a living world

/// What lies over the picture: one set for each screen of `LivingStage`. No
/// boxes: a shade at the top and the bottom carries the words, so the world
/// stays the whole screen.
struct LivingPanels: View {
    let stage: LivingStage
    let vm: DungeonRoomViewModel
    let dungeon: DungeonInfo
    let story: LivingStage.Story
    let top: CGFloat
    let bottom: CGFloat
    let showsWait: Bool
    let onLeave: () -> Void
    let onFight: () -> Void
    let onPage: () -> Void
    let onDossier: (BossInfo) -> Void
    /// A thing he drops: its card.
    let onItem: (LootPreview, BossInfo) -> Void
    /// His page in the Book.
    let onBook: (BossInfo) -> Void
    /// The room is empty: on to the next place.
    let onOnward: () -> Void
    let onWake: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch stage.screen {
            case .loading: loading
            case .film: LivingSkip(bottom: bottom) { stage.skip() }
            case .map: map
            case .card(let place): card(place)
            case .meet(let place): meet(place)
            case .calm(let place): calm(place)
            case .dark(let place): dark(place)
            case .clash: clash
            case .loot(let place): loot(place)
            case .fall, .won, .lost: EmptyView()
            }
            LivingLineView(line: stage.line)
                // Clear of the round buttons on both sides.
                .padding(.horizontal, LayoutConstants.screenPadding + Self.buttonSide + LayoutConstants.spaceSM)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, top + 172)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeOut(duration: reduceMotion ? 0 : MotionConstants.normal), value: stage.screen)
    }

    private func boss(_ place: Int) -> BossInfo? { dungeon.bosses[safe: place - 1] }
    private func home(_ place: Int) -> LivingStage.Story.Place? { story.places[safe: place - 1] }
    private var total: Int { dungeon.totalBosses }

    /// Whom the hero stands before on the map.
    private var standing: Int { vm.picksBoss ? stage.here : vm.currentBossIndex + 1 }

    private var shownPlace: Int { if case .card(let place) = stage.screen { place } else { standing } }

    // MARK: Loading

    private var loading: some View { LivingWait() }

    // MARK: Map

    private var map: some View {
        VStack(spacing: 0) {
            header(title: dungeon.name.tr, isWorld: true, onBack: onLeave)
            sideButton
            Spacer(minLength: 0)
            VStack(spacing: LayoutConstants.spaceMS) {
                LivingVitals(vm: vm)
                if let boss = boss(standing), !vm.isDungeonComplete {
                    Button { stage.go() } label: {
                        Text(tr("Face \(boss.name)", "Выйти на: \(boss.name.tr)"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .buttonStyle(.primary)
                    .accessibilityLabel("Face \(boss.name), boss \(standing) of \(total)")
                } else if vm.lap?.isAsleep == true {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Button(tr("Leave", "Уйти"), action: onLeave)
                            .buttonStyle(.secondary)
                        Button(tr("Wake them", "Разбудить их"), action: onWake)
                            .buttonStyle(.primary)
                            .accessibilityHint("Walk this dungeon again")
                    }
                } else {
                    Button(tr("Back to the map", "Назад к карте"), action: onLeave)
                        .buttonStyle(.primary)
                }
            }
            .livingFoot(bottom: bottom, shade: 150)
        }
        .transition(.opacity)
    }

    /// The whole dungeon, and back to the hero.
    private var sideButton: some View {
        Button { stage.world() } label: {
            Image("icon-map").resizable().interpolation(.high).scaledToFit().frame(width: 30, height: 30)
        }
        .buttonStyle(.forgedIcon(.round, size: Self.buttonSide))
        .accessibilityLabel("See the whole dungeon, or go back to your hero")
        // Hidden things are found by torchlight; without eyes, by name of the place.
        .accessibilityActions {
            ForEach(Array(vm.finds.prefix(total).enumerated()), id: \.offset) { index, thing in
                if thing != nil, vm.slainPlaces.contains(index + 1) || index == vm.currentBossIndex { Button(tr("Search \(home(index + 1)?.name ?? "place \(index + 1)")", "Обыскать: \(home(index + 1)?.name ?? "место \(index + 1)")")) { stage.find(at: index + 1) } }
            }
        }
        .padding(.top, LayoutConstants.spaceXS)
        .padding(.trailing, LayoutConstants.screenPadding)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private static let buttonSide: CGFloat = 48

    private func header(title: String, line: String? = nil, isWorld: Bool, onBack: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            Button(action: onBack) {
                Image("ui-back-gold").resizable().scaledToFit().frame(width: 24, height: 21)
            }
            .buttonStyle(.forgedIcon(.round, size: Self.buttonSide))
            .accessibilityLabel(isWorld ? "Leave the dungeon" : "Back to the map")

            VStack(spacing: LayoutConstants.space2XS) {
                Text(title)
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                    #if DEBUG
                    .onTapGesture(count: 3) { stage.toggleMeter() }
                    #endif
                Text(line ?? countLine)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                #if DEBUG
                if let meter = stage.meter {
                    Text(meter)
                        .font(DarkFantasyTheme.worldPinLine)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .multilineTextAlignment(.center)
                }
                #endif
            }
            .subtleShadow()
            .frame(maxWidth: .infinity)

            Button(action: onPage) {
                Image("hud-quests").resizable().interpolation(.high).scaledToFit().frame(width: 28, height: 28)
            }
            .buttonStyle(.forgedIcon(.round, size: Self.buttonSide))
            .accessibilityLabel("All bosses of the dungeon and their loot")
        }
        // The ten portraits: from one boss to another without looking for his place.
        .padding(.bottom, isWorld ? LayoutConstants.touchMin + LayoutConstants.spaceXS : 0)
        .overlay(alignment: .bottom) {
            if isWorld {
                WorldBossRow(bosses: dungeon.bosses, slain: vm.slainPlaces,
                             // A free lap opens only after all ten have fallen once.
                             beaten: vm.picksBoss ? Set(dungeon.bosses.map(\.id)) : vm.slainPlaces,
                             met: vm.picksBoss ? total : standing, shown: shownPlace, showsUnmet: true) { place in
                    HapticManager.light()
                    stage.look(at: place)
                }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, max(top, LayoutConstants.spaceMD))
        .padding(.bottom, LayoutConstants.spaceLG)
        .background(alignment: .top) {
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.livingDark.opacity(0.86), location: 0),
                .init(color: DarkFantasyTheme.livingDark.opacity(0.55), location: 0.55),
                .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
        }
    }

    private var countLine: String {
        if vm.isDungeonComplete { return story.quiet }
        return tr("\(vm.defeatedCount) of \(total) slain", "Убито: \(vm.defeatedCount) из \(total)") + (vm.picksBoss ? tr(" · tap whom to fight", " · нажми, с кем драться") : "")
    }

    // MARK: A place up close

    private func card(_ place: Int) -> some View {
        let isSlain = vm.slainPlaces.contains(place)
        // Everybody alive can be fought on a free lap, on the first one only the next.
        let isOpen = !isSlain && (vm.picksBoss || place == standing)
        let isNext = place == vm.defeatedCount + 2
        return VStack(spacing: 0) {
            header(title: dungeon.name.tr, isWorld: true, onBack: onLeave)
            Spacer(minLength: 0)
            VStack(spacing: LayoutConstants.spaceXS) {
                Text(home(place)?.name ?? "")
                    .font(DarkFantasyTheme.worldName)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .multilineTextAlignment(.center)
                Text(isSlain ? tr("\(boss(place)?.name ?? "The boss"), slain", "\(boss(place)?.name ?? "Босс"), убит") : isOpen ? boss(place)?.name ?? "" : isNext ? tr("Someone is waiting there", "Там кто-то ждёт") : tr("Closed", "Закрыто"))
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(isSlain ? DarkFantasyTheme.worldLine : DarkFantasyTheme.livingBlood)
                Text(home(place)?.lore ?? "")
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .livingWords()
                    .padding(.top, LayoutConstants.spaceXS)
                if !isOpen {
                    Text(isSlain ? story.rest : openingLine(place))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                        .livingWords()
                }
                if let boss = boss(place), boss.randomGear != nil {
                    WorldDropRow(boss: boss, onItem: { onItem($0, boss) })
                        .padding(.top, LayoutConstants.spaceXS)
                }
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button(tr("Leave it", "Оставить")) { stage.closeCard() }
                        .buttonStyle(.secondary)
                    Button(isSlain ? tr("Visit the room", "Зайти в комнату") : isOpen ? tr("Go in", "Войти") : tr("Peek inside", "Заглянуть")) { stage.visit() }
                        .buttonStyle(.fight)
                }
                .padding(.top, LayoutConstants.spaceMS)
            }
            .livingFoot(bottom: bottom, shade: 190)
        }
        .transition(.opacity)
    }

    /// "The crow bridge is laid when the Fire Imp falls."
    private func openingLine(_ place: Int) -> String {
        guard let bridge = story.bridges[safe: place - 1], let guardian = boss(place - 1) else { return "" }
        let name = guardian.name.hasPrefix("The ") ? guardian.name.dropFirst(4).description : guardian.name
        return "\(bridge) \(story.rises) when the \(name) falls."
    }

    // MARK: He stands before you

    @ViewBuilder
    private func meet(_ place: Int) -> some View {
        if let boss = boss(place) {
            VStack(spacing: 0) {
                roomHeader(place)
                Spacer(minLength: 0)
                VStack(spacing: LayoutConstants.spaceSM) {
                    if let gap = boss.door?.levelGap { LevelGapPlate(gap: gap) }
                    LivingName(text: boss.name.tr)
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForgedTag(text: tr("Level \(boss.level)", "Уровень \(boss.level)"), ink: DarkFantasyTheme.goldBright, height: 30)
                        ForgedTag(text: tr("\(boss.hp) HP", "\(boss.hp) ХП"), ink: DarkFantasyTheme.diceSheetHitText, height: 30)
                    }
                    if !boss.hookLine.isEmpty {
                        Text(boss.hookLine)
                            .font(DarkFantasyTheme.body.italic())
                            .foregroundStyle(DarkFantasyTheme.worldInk)
                            .livingWords()
                    }
                    if boss.randomGear != nil {
                        WorldDropRow(boss: boss, onItem: { onItem($0, boss) })
                    }
                    HStack(spacing: LayoutConstants.spaceSM) {
                        // The scroll above shows every boss; here one reads about him and the
                        // place (Art, 2026-12-29: two scrolls looked like one button twice).
                        Button { onBook(boss) } label: {
                            Image("lore-book").resizable().interpolation(.high).scaledToFit()
                                .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                        }
                        .buttonStyle(.secondary)
                        .frame(width: LayoutConstants.buttonHeightLG)
                        .accessibilityLabel("\(boss.name) in the Book")
                        .accessibilityHint("Opens his page in the Library")
                        fightButton(boss)
                    }
                    .padding(.top, LayoutConstants.spaceXS)
                }
                .livingFoot(bottom: bottom, shade: 200)
            }
            .transition(.opacity)
        }
    }

    /// Inside a run of the first lap the next fight is free; later laps ask for every boss.
    private func fightButton(_ boss: BossInfo) -> some View {
        let cost = vm.fightCost
        return Button(action: onFight) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("Fight", "В бой"))
                if cost > 0 {
                    HStack(spacing: LayoutConstants.space2XS) {
                        Image("icon-stamina").resizable().scaledToFit().frame(width: 26, height: 26)
                        Text("\(cost)")
                    }
                    .opacity(vm.stamina >= cost ? 1 : 0.6)
                }
            }
        }
        .buttonStyle(.fight)
        .accessibilityLabel(cost == 0 ? "Fight \(boss.name)" : "Fight \(boss.name), costs \(cost) stamina")
    }

    private func roomHeader(_ place: Int) -> some View {
        header(title: tr("Boss \(place) of \(total)", "Босс \(place) из \(total)"), line: home(place)?.name ?? "", isWorld: false) { stage.back() }
    }

    // MARK: He is dead

    @ViewBuilder
    private func loot(_ place: Int) -> some View {
        if let room = vm.victoryRoom {
            LivingLoot(
                stage: stage, vm: vm, room: room, name: boss(place)?.name ?? "",
                onwardTitle: vm.isDungeonComplete ? story.last : story.deeper, top: top, bottom: bottom, onOnward: onOnward
            )
            .transition(.opacity)
        }
    }

    // MARK: Rooms without a fight

    private func calm(_ place: Int) -> some View {
        VStack(spacing: 0) {
            roomHeader(place)
            Spacer(minLength: 0)
            VStack(spacing: LayoutConstants.spaceSM) {
                LivingName(text: boss(place)?.name ?? "")
                Text(tr("Slain", "Убит"))
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(DarkFantasyTheme.worldLine)
                Text(home(place)?.lore ?? "")
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .livingWords()
                if let boss = boss(place) {
                    Button(tr("Open dossier", "Открыть досье")) { onDossier(boss) }
                        .buttonStyle(.secondary)
                        .padding(.top, LayoutConstants.spaceXS)
                }
            }
            .livingFoot(bottom: bottom, shade: 160)
        }
        .transition(.opacity)
    }

    private func dark(_ place: Int) -> some View {
        VStack(spacing: 0) {
            roomHeader(place)
            Spacer(minLength: 0)
            VStack(spacing: LayoutConstants.spaceSM) {
                LivingName(text: "???")
                if let guardian = boss(place - 1) {
                    Text(tr("Beat \(guardian.name) to see who lives here.", "Побей босса \(guardian.name.tr) и узнаешь, кто здесь живёт."))
                        .font(DarkFantasyTheme.body.italic())
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .livingWords()
                }
            }
            .livingFoot(bottom: bottom, shade: 130)
        }
        .transition(.opacity)
    }

    // MARK: The table is being laid

    private var clash: some View {
        VStack {
            Spacer()
            if showsWait {
                HexPulseLoader(.compact)
                    .padding(.bottom, bottom + LayoutConstants.space2XL)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Parts

extension View {
    /// The words at the bottom, over a shade that starts a little above them.
    func livingFoot(bottom: CGFloat, shade: CGFloat) -> some View {
        self
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, max(bottom, LayoutConstants.spaceMD))
            .frame(maxWidth: .infinity)
            .background(alignment: .bottom) {
                GeometryReader { box in
                    LinearGradient(stops: [
                        .init(color: DarkFantasyTheme.livingDark.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.livingDark.opacity(0.6), location: 0.42),
                        .init(color: DarkFantasyTheme.livingDark.opacity(0.9), location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                    .frame(height: box.size.height + shade)
                    .offset(y: -shade)
                }
                .allowsHitTesting(false)
            }
    }

    func livingWords() -> some View {
        LivingBalance {
            multilineTextAlignment(.center).lineLimit(4)
        }
        .frame(maxWidth: 330)
        .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
        .shadow(color: DarkFantasyTheme.livingDark, radius: 6)
    }
}

/// Lines of about the same length: the narrowest width that needs no more lines
/// than the widest one. A single word on the last line looks like a mistake.
private struct LivingBalance: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        guard let text = subviews.first else { return .zero }
        // Whatever height is left over: a crowded card cut a long line to one row.
        let widest = text.sizeThatFits(.init(width: proposal.width, height: nil))
        guard let width = proposal.width, width.isFinite, widest.width > 40 else { return widest }
        var tooNarrow = widest.width / 2, enough = widest.width
        while enough - tooNarrow > 4 {
            let middle = (enough + tooNarrow) / 2
            if text.sizeThatFits(.init(width: middle, height: nil)).height > widest.height { tooNarrow = middle } else { enough = middle }
        }
        return CGSize(width: enough, height: widest.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
    }
}

/// His name falls onto the screen: the slam of the old intro, kept to the word.
struct LivingName: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDown = false

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.bossNameHero)
            .foregroundStyle(DarkFantasyTheme.worldInk)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .shadow(color: DarkFantasyTheme.livingDark, radius: 0, y: 2)
            .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
            .scaleEffect(isDown || reduceMotion ? 1 : 1.9, anchor: UnitPoint(x: 0.5, y: 0.8))
            .opacity(isDown ? 1 : 0)
            .accessibilityAddTraits(.isHeader)
            .onAppear {
                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.68)) { isDown = true }
            }
    }
}

/// Health and stamina: what a fight asks for.
private struct LivingVitals: View {
    let vm: DungeonRoomViewModel
    @Environment(AppState.self) private var appState

    var body: some View {
        if let hero = appState.currentCharacter {
            HStack(spacing: LayoutConstants.spaceMD) {
                HPBarView(currentHp: hero.currentHp, maxHp: hero.maxHp, size: .widget)
                    .frame(width: 210)
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("icon-stamina").resizable().scaledToFit().frame(width: 28, height: 28)
                    Text("\(vm.stamina)")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.worldInk)
                        .monospacedDigit()
                }
                .subtleShadow()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Stamina, \(vm.stamina) of \(vm.maxStamina)")
            }
        }
    }
}

/// What the place says. It comes, stays as long as the script wants and goes.
private struct LivingLineView: View {
    let line: LivingStage.Line?
    @State private var shown: LivingStage.Line?
    /// Said already: coming back from another screen starts the task again.
    @State private var said: UUID?

    var body: some View {
        ZStack {
            if let shown {
                LivingBalance { Text(shown.text).multilineTextAlignment(.center) }
                    .font(DarkFantasyTheme.diceSheetTitle)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .shadow(color: DarkFantasyTheme.livingDark, radius: 1, y: 1)
                    .shadow(color: DarkFantasyTheme.livingDark, radius: 8)
                    .id(shown.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: shown)
        .task(id: line?.id) {
            guard let line, line.id != said else { return shown = nil }
            said = line.id
            shown = line
            AccessibilityNotification.Announcement(line.text).post()
            try? await Task.sleep(for: .seconds(line.seconds))
            if !Task.isCancelled { shown = nil }
        }
    }
}

/// Unpacking takes a blink on most phones: the loader comes only when it does not.
private struct LivingWait: View {
    @State private var isShown = false

    var body: some View {
        HexPulseLoader(.compact)
            .opacity(isShown ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(900))
                if !Task.isCancelled { withAnimation(.easeOut(duration: MotionConstants.normal)) { isShown = true } }
            }
    }
}

/// A scene plays: the hint comes only when it turns out to be a long one.
private struct LivingSkip: View {
    let bottom: CGFloat
    let action: () -> Void
    @State private var isShown = false

    var body: some View {
        VStack {
            Spacer()
            Button(action: action) {
                Text(tr("Tap to skip", "Нажми, чтобы пропустить"))
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .subtleShadow()
                    .frame(minWidth: 140, minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(isShown ? 1 : 0)
            .padding(.bottom, max(bottom, LayoutConstants.spaceMD))
        }
        .frame(maxWidth: .infinity)
        .task {
            try? await Task.sleep(for: .milliseconds(1600))
            if !Task.isCancelled { withAnimation(.easeOut(duration: MotionConstants.normal)) { isShown = true } }
        }
    }
}
