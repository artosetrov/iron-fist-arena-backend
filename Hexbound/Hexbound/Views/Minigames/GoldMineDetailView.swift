import SwiftUI

/// Gold Mine: the living mine (2026-12-26, prototype "Hexbound — живая шахта").
/// One painted cut through the mountain; everything the screen used to list stands
/// in it. On top only the wallet, the foreman and the one button that matters now;
/// a tap on a cave brings its panel. The picture is `MineScene` + `MineRenderer`,
/// the money is `GoldMineViewModel`, as before.
struct GoldMineDetailView: View {
    @Environment(AppState.self) var appState
    @Environment(GameDataCache.self) private var cache
    @State var vm: GoldMineViewModel?
    @State private var stage = MineStage()
    /// Tunnel whose details sheet is open.
    @State private var details: MineTunnelTarget?
    /// Ride asked for from the sheet — opened once the sheet is gone.
    @State private var rideAfterSheet: Int?
    @State private var isTalking = false
    /// Carts of the running haul: paid together, when the last one is up.
    @State private var hauled: [Int] = []
    @State private var foremanLine = 0
    /// 1 Hz ticker, built once instead of on every `body` redraw.
    private let ticker = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    private static let cageAnchor = "mine-cage"

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            picture
            if stage.isBroken {
                ErrorStateView.loadFailed { Task { await stage.reopen() } }
            } else if let vm, stage.isReady {
                interface(vm)
            } else {
                HexPulseLoader(.standard)
            }
        }
        .overlay {
            if let vm, let reward = vm.claimReward {
                MineClaimRewardView(reward: reward, onDismiss: {
                    // A correction (e.g. the chest) that landed while the
                    // modal was closing stays up instead of being dropped.
                    if vm.claimReward == reward { vm.claimReward = nil }
                })
                .transition(.opacity)
                .zIndex(ZLayer.takeover)
            }
        }
        .animation(MotionConstants.smooth, value: vm?.claimReward != nil)
        .fullScreenCover(item: Binding(
            get: { vm?.pendingRide },
            set: { vm?.pendingRide = $0 }
        )) { session in
            CartRideView(
                session: session,
                terms: vm?.economy?.ride,
                onSettle: { report in
                    guard let vm else { throw CancellationError() }
                    return try await vm.settleRide(report, session: session)
                },
                onUnavailable: { vm?.rideUnavailable() }
            )
        }
        .sheet(item: $details, onDismiss: {
            guard let index = rideAfterSheet else { return }
            rideAfterSheet = nil
            Task { await vm?.startRide(slotIndex: index) }
        }) { target in
            if let vm {
                MineTunnelSheet(index: target.id, vm: vm) {
                    rideAfterSheet = target.id
                    details = nil
                }
            }
        }
        .modifier(ThorgulTalk(isPresented: $isTalking))
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .npcHint(.goldMine, isReady: vm != nil && stage.isReady)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Gold Mine")
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                findsButton
            }
            .noGlassPlatter()
        }
        .onAppear {
            AmbientManager.shared.setZone(.goldMine)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
        .task {
            if vm == nil { vm = GoldMineViewModel(appState: appState, cache: cache) }
            connect()
            #if DEBUG
            MinePreviewView.stage = stage
            #endif
            let status = Task { await vm?.loadStatus() }
            await stage.open()
            await status.value
        }
        .onReceive(ticker) { now in
            vm?.tick(now: now)
            showTunnels()
        }
        .onChange(of: vm?.slots) { showTunnels() }
        .onChange(of: vm?.maxSlots) { showTunnels() }
        .onChange(of: vm?.recentHaul) { _, haul in
            guard let haul else { return }
            // The balance is credited already; the coins catch it up.
            appState.currencyFlights.gain(.gold, amount: haul.gold, from: Self.cageAnchor)
            appState.currencyFlights.gain(.gems, amount: haul.gems, from: Self.cageAnchor)
            vm?.recentHaul = nil
        }
    }

    // MARK: - The picture

    private var picture: some View {
        ZStack {
            MineCanvasView(stage: stage, isPaused: vm?.pendingRide != nil)
                .opacity(stage.isReady ? 1 : 0)
                .animation(MotionConstants.smooth, value: stage.isReady)
            Color.clear
                .frame(width: 1, height: 1)
                .flightAnchor(Self.cageAnchor)
                .position(stage.cage)
                .allowsHitTesting(false)
            if let vm, stage.isReady, !vm.slots.isEmpty {
                MineTagsLayer(stage: stage, vm: vm, tunnelCount: tunnelCount(vm))
            }
            // The bar, the wallet and the button read over any part of the painting.
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.75), location: 0),
                    .init(color: .clear, location: 0.2),
                    .init(color: .clear, location: 0.8),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.8), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
    }

    /// The caves of the painting, and any older tunnels beyond them.
    private func tunnelCount(_ vm: GoldMineViewModel) -> Int { max(MineMap.caves.count, vm.maxSlots) }

    private func showTunnels() {
        guard let vm, !vm.slots.isEmpty else { return }
        #if DEBUG
        if MinePreviewView.holdsTunnels { return }
        #endif
        stage.set((0..<tunnelCount(vm)).map { index in
            guard index < vm.maxSlots else { return .sealed }
            switch vm.phase(index) {
            case .idle: return .idle
            case .ready: return .ready
            case .mining:
                let slot = vm.slot(index)
                return .mining(start: slot.startDate ?? .now, end: slot.endDate ?? .distantFuture)
            }
        })
    }

    private func connect() {
        stage.onForeman = { talk() }
        stage.onArrived = { index in
            hauled.append(index)
            pay()
        }
        stage.onHaulEnded = { showTunnels() }
    }

    // MARK: - Hauling and sending

    /// How many carts the running haul brings.
    @State private var expected = 0

    private func haul(_ tunnels: [Int]) {
        guard !stage.isBusy, !tunnels.isEmpty else { return }
        HapticManager.medium()
        hauled = []
        expected = tunnels.count
        stage.haul(tunnels)
    }

    /// The server pays when the cart is really up: leaving halfway loses nothing.
    private func pay() {
        guard let vm, hauled.count >= expected, let first = hauled.first else { return }
        let count = hauled.count
        hauled = []
        Task {
            if count > 1 { await vm.collectAll() } else { await vm.collect(slotIndex: first) }
        }
    }

    private func send(_ tunnels: [Int]) {
        guard let vm, let first = tunnels.first else { return }
        HapticManager.medium()
        stage.showSending(first)
        for index in tunnels { Task { await vm.startMining(slotIndex: index) } }
    }

    private func talk() {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        withTransaction(.keeperTalk) { isTalking = true }
    }

    // MARK: - Interface

    @ViewBuilder
    private func interface(_ vm: GoldMineViewModel) -> some View {
        if vm.slots.isEmpty {
            if vm.isLoading {
                HexPulseLoader(.standard)
            } else {
                ErrorStateView.loadFailed { Task { await vm.loadStatus() } }
            }
        } else {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    Button {
                        appState.mainPath.append(AppRoute.currencyPurchase())
                    } label: {
                        CurrencyDisplay(gold: vm.gold, gems: vm.gems, size: .widget)
                            .wallet()
                            .padding(.horizontal, LayoutConstants.spaceMS)
                            .padding(.vertical, LayoutConstants.spaceXS)
                            .background(DarkFantasyTheme.bgAbyss.opacity(0.78), in: Capsule())
                            .frame(minHeight: LayoutConstants.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Get more gold and gems")
                    Spacer()
                    ActiveQuestBanner(questTypes: ["gold_mine_collect"], style: .seal)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                Spacer(minLength: 0)
                Group {
                    if let panel = stage.panel {
                        panelView(panel, vm)
                    } else if !stage.isBusy {
                        foot(vm)
                    }
                }
                .transition(.opacity)
            }
            .animation(.easeOut(duration: MotionConstants.fast), value: stage.panel)
            .animation(.easeOut(duration: MotionConstants.fast), value: stage.isBusy)
        }
    }

    private var findsButton: some View {
        Button {
            HapticManager.light()
            stage.pointToFind()
        } label: {
            ForgedTag(text: "\(stage.found.count)/\(MineFind.all.count)", icon: "icon-map", ink: DarkFantasyTheme.textPrimary, height: 30)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Finds: \(stage.found.count) of \(MineFind.all.count)")
        .accessibilityHint("Leads to something in the rock")
    }

    @ViewBuilder
    private func panelView(_ panel: MineStage.Panel, _ vm: GoldMineViewModel) -> some View {
        switch panel {
        case .tunnel(let index):
            MineTunnelPanel(
                index: index, vm: vm,
                onSend: { send([index]) },
                onHaul: { haul([index]) },
                onRide: { Task { await vm.startRide(slotIndex: index) } },
                onDetails: { details = MineTunnelTarget(id: index) },
                onClose: { stage.close() }
            )
        case .vault:
            MineVaultPanel(expedition: vm.expedition, economy: vm.economy) { stage.close() }
        case .find(let id):
            if let find = MineFind.all.first(where: { $0.id == id }) {
                MineFindPanel(find: find) { stage.close() }
            }
        }
    }

    // MARK: - The foreman and the one button

    private func foot(_ vm: GoldMineViewModel) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: LayoutConstants.spaceSM) {
                Button(action: talk) {
                    Image("npc-mine-face")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 50)
                        .clipShape(Circle())
                        .frame(width: 64, height: 64)
                        .background(ForgedIconPlate(kind: .round))
                }
                .buttonStyle(.scalePress)
                .accessibilityLabel("Talk to Thorgul, the mine foreman")
                mainAction(vm, now: context.date)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: 480)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceSM)
    }

    @ViewBuilder
    private func mainAction(_ vm: GoldMineViewModel, now: Date) -> some View {
        let ready = (0..<vm.maxSlots).filter { vm.phase($0, now: now) == .ready && !vm.isBusy($0) }
        let idle = (0..<vm.maxSlots).filter { vm.phase($0, now: now) == .idle && !vm.isBusy($0) }
        if !ready.isEmpty {
            Button {
                haul(ready)
            } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text(ready.count > 1 ? "Haul Up All" : "Haul Up")
                    if vm.readyGold > 0 {
                        MineIcon(name: "icon-gold", size: 22)
                        Text("\(vm.readyGold)").monospacedDigit()
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(vm.isCollectingAll)
        } else if !idle.isEmpty {
            Button {
                send(idle)
            } label: {
                Text(idle.count > 1 ? "Send \(idle.count) Carts" : "Send Cart")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
        } else {
            foremanSays(vm, now: now)
        }
    }

    /// Nothing to press: the foreman says when there will be. A tap, and he explains the mine.
    private func foremanSays(_ vm: GoldMineViewModel, now: Date) -> some View {
        let lines = vm.foremanLines(now: now)
        return Button {
            HapticManager.light()
            foremanLine += 1
        } label: {
            Text(lines[foremanLine % max(lines.count, 1)])
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: LayoutConstants.touchMin, alignment: .leading)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.vertical, LayoutConstants.spaceXS)
                .background(DarkFantasyTheme.bgAbyss.opacity(0.82), in: RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
        }
        .buttonStyle(.plain)
        .accessibilityHint("The foreman's next line")
    }
}

/// Thorgul over his mine, as every keeper is shown over his house.
private struct ThorgulTalk: ViewModifier {
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        if let thorgul = CityTalk.keeper("mine") {
            content.keeperTalkCover(isPresented: $isPresented, keeper: thorgul)
        } else {
            content
        }
    }
}
