//
//  DiceTableScene.swift
//  Hexbound
//
//  The 3D dice table (RealityKit, ARView in non-AR mode — the app targets
//  iOS 17, RealityView needs 18). Owns the felt, the dice, the camera and
//  every animation; DiceBattleViewModel drives it through a handful of async
//  calls and stays the only place that talks to the server.
//
//  The face that lands always comes from the server. A throw is a baked clip
//  (DiceThrowLibrary); while the die spins in the air the visual cube turns
//  inside its physics box by one of the 24 cube symmetries so the server's
//  face is the one on top when it settles (DiceCube.correction).
//  Spec: docs/06_game_systems/DICE_3D_THROW.md.
//

import Combine
import RealityKit
import SwiftUI
import UIKit
import simd

/// What SwiftUI draws over the 3D table, in the ARView's coordinates.
@MainActor
@Observable
final class DiceTableOverlay {
    /// Top-face centre of each die resting in its slot.
    var slotPoints: [DiceBattleViewModel.Slot: CGPoint] = [:]
    var labelPoints: [DiceTableLabel: CGPoint] = [:]
    /// On-screen edge of a die in its slot, points.
    var dieSize: CGFloat = 56
    /// Dice rest in their slots — labels, chips and status tags may show.
    var labelsVisible = false
    /// Waiting for the player to grab and throw.
    var awaitingThrow = false
    var holding = false
    /// Where the "flick" cue sits (above your dice in the tray).
    var cuePoint: CGPoint = .zero
    /// The middle of the mat: the throw's ribbon and the fight's news.
    var centerPoint: CGPoint = .zero
    /// The camera has framed the table — fade the view in.
    var ready = false
}

enum DiceTableLabel: Hashable {
    /// Under your two dice: the ATTACK and GUARD labels.
    case yourStrike, yourGuard
    /// The middle of each lane: its verdict.
    case chipMine, chipTheirs
    /// Where the opponent's dice meet the table, nearest you: the lane arrows end there.
    case theirFront
}

@MainActor
final class DiceTableScene {
    typealias Slot = DiceBattleViewModel.Slot

    // MARK: Layout (table units — must match scripts/dice-throws/generate.mjs)

    nonisolated static let tableHalf = SIMD2<Float>(2.05, 3.05)
    /// The mat's leather sheet sticks out this far past the felt.
    static let lip: Float = 0.025
    /// The wooden board under the mat: how far it sticks out, and how thick it is. The
    /// duel halls (`DuelHalls`) show past it, so nothing else may be drawn there.
    nonisolated static let boardRim: Float = 0.09
    static let boardThickness: Float = 0.24
    private static let boardTop: Float = -0.045
    static let handHeight: Float = 1.35
    private static let tilt: Float = 0.26
    private nonisolated static let half = DiceCube.half
    private nonisolated static let oa2Scale: Float = 0.72
    /// Distance of the two slot rows from the middle of the mat — wide enough that
    /// the result plaques sit between the rows, clear of the dice.
    private nonisolated static let slotRow: Float = 1.22

    nonisolated static func slotPosition(_ slot: Slot) -> SIMD3<Float> {
        switch slot {
        case .pa: return [-0.95, half, slotRow]
        case .od: return [-0.95, half, -slotRow]
        case .oa: return [0.95, half, -slotRow]
        case .pd: return [0.95, half, slotRow]
        case .oa2: return [1.66, half * oa2Scale, -1.76]
        }
    }

    /// Where the dice wait: right of the portraits, which reach over the mat on the left
    /// (Art, 2026-12-25: a bigger table), and clear of the columns. A throw's clip starts
    /// from its own tray; `Playback.startOffset` eases the die over.
    static func trayPosition(_ slot: Slot) -> SIMD3<Float> {
        switch slot {
        case .pa: return [0, half, 2.1]
        case .pd: return [1, half, 2.1]
        case .oa: return [1, half, -1.6]
        case .od: return [0, half, -1.6]
        case .oa2: return [1.3, half * oa2Scale, -2.5]
        }
    }

    /// Clip die index → slot (generate.mjs: your attack, your guard, enemy attack, enemy guard).
    private static let clipSlots: [Slot] = [.pa, .pd, .oa, .od]

    // MARK: State

    let overlay = DiceTableOverlay()
    /// Tap on a die resting in its slot.
    var onTapDie: ((Slot) -> Void)?

    private var arView: ARView?
    // Lazy: SwiftUI builds (and drops) a spare scene each time the duel screen's
    // body runs; only the one that gets a view should touch RealityKit.
    private lazy var root = AnchorEntity(world: SIMD3<Float>(0, 0, 0))
    private lazy var camera = PerspectiveCamera()
    private var felt: ModelEntity?
    /// The mat is being painted; the table waits for it.
    private var laying: Task<Void, Never>?
    private var stageCue: Cancellable?
    private var dice: [Slot: DieEntity] = [:]
    /// The light a face with a rune throws on the felt, one under every die.
    private var pools: [Slot: ModelEntity] = [:]
    private var breathCount = 0
    private var updateSub: Cancellable?
    private var clock: Double = 0
    private var tweens: [Tween] = []
    private var playbacks: [Playback] = []
    private var hold: Hold?
    private var touchStart: (point: CGPoint, time: Double)?
    private var mat: DiceTableMat?
    private var nests: DuelHallPair?

    private var camDistance: Float = 12
    private var camTarget = SIMD3<Float>(0, 0, 0.1)
    private var fitBudget = 60
    private var fittedBounds: CGSize = .zero
    /// The part of the view the mat must fit in (the header and the buttons sit over the rest).
    private var frameInsets = UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4)
    private var fittedInsets = UIEdgeInsets.zero

    private var roundWaiter: CheckedContinuation<Void, Never>?
    private var pendingRound: PendingRound?
    private var autoThrowAt: Double?
    /// A flick that came before the round's roll (`armEarly`): the dice keep
    /// rattling in the hand until `throwRound` brings the roll, then fly.
    private var queuedFlick: (angle: Float, speed: Float)?
    private var hopWaiters: [Slot: CheckedContinuation<Void, Never>] = [:]
    private var lastImpactSound: Double = -1
    private var lastImpactHaptic: Double = -1
    private var inSlots = false
    /// Where each die rested before it flew at a portrait.
    private var strikeHomes: [Slot: (position: SIMD3<Float>, orientation: simd_quatf)] = [:]
    private var camShake: Float = 0
    /// Blood in the air and on the board (DiceBloodSplat).
    private var drops: [BloodDrop] = []
    private var stains: [ModelEntity] = []
    private static let maxStains = 110
    /// What flies off a blow and lies on the board after it, made behind the curtain and used again:
    /// a crit made some hundred of them in the very frames that show it.
    private lazy var bloodDrops = PiecePool(root) { ModelEntity(mesh: DiceBloodSplat.dropMesh, materials: [DiceBloodSplat.dropMaterial]) }
    private lazy var bloodStains = PiecePool(root) { ModelEntity(mesh: DiceBloodSplat.stainMesh, materials: []) }
    private lazy var woodChips = PiecePool(root) { ModelEntity(mesh: DiceBoardScars.chipMesh, materials: []) }
    private lazy var teeth = PiecePool(root) { ModelEntity(mesh: DiceBoardScars.toothMesh, materials: []) }

    private struct BloodDrop {
        let entity: ModelEntity
        var velocity: SIMD3<Float>
        let size: Float
    }

    /// Wood chips and teeth knocked off by a blow (DiceBoardScars): in the air
    /// they tumble and bounce; at rest they stay with the stains.
    private var debris: [Debris] = []
    private var restingDebris: [(piece: ModelEntity, tooth: Bool)] = []
    private static let maxDebris = 70
    /// Burns, frost and acid where element blows landed.
    private var scars: [ModelEntity] = []
    private static let maxScars = 14

    private struct Debris {
        let entity: ModelEntity
        var velocity: SIMD3<Float>
        let spinAxis: SIMD3<Float>
        var spin: Float
        /// Half its thickness when lying flat, so it rests on the board, not in it.
        let rest: Float
        var bounces: Int
        let tooth: Bool
    }

    private struct PendingRound {
        let roll: DiceRollView
    }

    // MARK: - View

    func makeView() -> ARView {
        if let arView { return arView }
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        // See-through: the duel halls stand behind the board.
        view.environment.background = .color(.clear)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.renderOptions.insert(.disableMotionBlur)
        view.renderOptions.insert(.disableDepthOfField)
        view.renderOptions.insert(.disableCameraGrain)
        view.renderOptions.insert(.disablePersonOcclusion)
        build()
        updateSub = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = event.deltaTime
            MainActor.assumeIsolated { self?.tick(dt) }
        }
        arView = view
        return view
    }

    /// Re-subscribe to frame updates if the screen comes back after `teardown`.
    func resume() {
        guard let view = arView, updateSub == nil else { return }
        updateSub = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = event.deltaTime
            MainActor.assumeIsolated { self?.tick(dt) }
        }
    }

    /// Releases anything still waiting on an animation (screen left mid-throw).
    func teardown() {
        updateSub?.cancel()
        updateSub = nil
        queuedFlick = nil
        let pending = tweens
        tweens.removeAll()
        pending.forEach { $0.done?() }
        playbacks.forEach { $0.finish() }
        playbacks.removeAll()
        roundWaiter?.resume()
        roundWaiter = nil
        hopWaiters.values.forEach { $0.resume() }
        hopWaiters.removeAll()
        pendingRound = nil
        hold = nil
        clearBlood()
    }

    // MARK: - Scene setup

    private func build() {
        camera.camera.fieldOfViewInDegrees = 34
        root.addChild(camera)
        // Stains and scars, painted while the fight opens, not on the first blow. The pieces of two
        // crits and what they leave lie ready too, a few a frame.
        Task { [weak self] in
            await Self.preparePool()
            await DiceBloodSplat.prewarm()
            await DiceBoardScars.prewarm()
            for _ in 0..<12 {
                guard let self, self.arView != nil else { return }
                self.bloodDrops.stock(6, upTo: 60)
                self.bloodStains.stock(8, upTo: 90)
                self.woodChips.stock(3, upTo: 26)
                self.teeth.stock(1, upTo: 6)
                try? await Task.sleep(for: .milliseconds(16))
            }
            await self?.rehearse()
        }

        let key = DirectionalLight()
        key.light.color = UIColor(red: 1, green: 0.88, blue: 0.72, alpha: 1)
        key.light.intensity = 3200
        key.shadow = DirectionalLightComponent.Shadow(maximumDistance: 14, depthBias: 1.6)
        key.look(at: .zero, from: [-3.2, 9, 3.5], relativeTo: nil)
        root.addChild(key)

        let fill = DirectionalLight()
        fill.light.color = UIColor(red: 0.55, green: 0.62, blue: 0.85, alpha: 1)
        fill.light.intensity = 700
        fill.look(at: .zero, from: [3, 4, -6], relativeTo: nil)
        root.addChild(fill)

        let rimLight = PointLight()
        rimLight.light.color = UIColor(red: 0.37, green: 0.49, blue: 1, alpha: 1)
        rimLight.light.intensity = 24000
        rimLight.light.attenuationRadius = 12
        rimLight.position = [3, 3.2, -4.5]
        root.addChild(rimLight)

        let candle = PointLight()
        candle.light.color = UIColor(red: 1, green: 0.6, blue: 0.29, alpha: 1)
        candle.light.intensity = 16000
        candle.light.attenuationRadius = 9
        candle.position = [-2.6, 2.2, 3.4]
        root.addChild(candle)

        // Felt — the mat texture arrives with setMat.
        let half = Self.tableHalf
        let felt = ModelEntity(mesh: .generatePlane(width: half.x * 2, depth: half.y * 2),
                               materials: [SimpleMaterial(color: UIColor(DarkFantasyTheme.bgSecondary), roughness: 0.95, isMetallic: false)])
        root.addChild(felt)
        self.felt = felt

        // No frame: the mat is a thin leather sheet lying on the table (Art, 2026-12-10).
        let lip = Self.lip
        let sheet = ModelEntity(mesh: .generateBox(size: [half.x * 2 + lip * 2, 0.04, half.y * 2 + lip * 2]),
                                materials: [SimpleMaterial(color: UIColor(red: 0.086, green: 0.063, blue: 0.047, alpha: 1),
                                                           roughness: 0.8, isMetallic: false)])
        sheet.position = [0, -0.022, 0]
        root.addChild(sheet)

        // A dark wooden board carries the mat; past it are the duel halls.
        let board = ModelEntity(
            mesh: .generateBox(size: [(half.x + Self.boardRim) * 2, Self.boardThickness, (half.y + Self.boardRim) * 2], cornerRadius: 0.05),
            materials: [SimpleMaterial(color: UIColor(red: 0.15, green: 0.095, blue: 0.06, alpha: 1), roughness: 0.7, isMetallic: false)]
        )
        board.position = [0, Self.boardTop - Self.boardThickness / 2, 0]
        root.addChild(board)
        Task { [root = self.root] in
            if let shade = await Self.boardShade() { root.addChild(shade) }
        }

        // Dice
        for slot in [Slot.pa, .pd, .oa, .od, .oa2] {
            let kind: DiceKind = (slot == .pd || slot == .od) ? .guardDie : .attack
            let die = DieEntity(kind: kind)
            if slot == .oa2 {
                die.entity.scale = SIMD3(repeating: Self.oa2Scale)
                die.entity.isEnabled = false
            }
            root.addChild(die.entity)
            dice[slot] = die
            let pool = ModelEntity(mesh: DiceBoardScars.plane, materials: [])
            pool.isEnabled = false
            root.addChild(pool)
            pools[slot] = pool
        }
        placeInTrays()
        placeCamera()
    }

    /// One piece of every kind lies inside the board for a moment, where nobody sees it: what they are made
    /// of is ready, and the engine has learnt to draw it, before the first blow. (That blow held the main
    /// thread for half a second on a simulator, 2026-12-31.)
    private func rehearse() async {
        func frame() async { try? await Task.sleep(for: .milliseconds(16)) }
        _ = DiceBoardScars.charMaterial
        await frame()
        _ = DiceBoardScars.toothMaterials
        await frame()
        _ = DiceBoardScars.woodMaterials
        // The table comes two seconds later at the latest.
        for _ in 0..<200 where !isStaged { await frame() }
        guard isStaged else { return }
        let inside = SIMD3<Float>(0, Self.boardTop - Self.boardThickness / 2, 0.1), small = SIMD3<Float>(repeating: 0.05)
        let pieces: [(pool: PiecePool, material: (any RealityKit.Material)?)] = [
            (woodChips, DiceBoardScars.woodMaterials.first), (teeth, DiceBoardScars.toothMaterials.first),
            (bloodStains, DiceBloodSplat.any(big: true)?.material), (bloodDrops, nil),
        ]
        let shown = pieces.map { pool, material -> (pool: PiecePool, piece: ModelEntity) in
            let piece = pool.take()
            if let material { piece.model?.materials = [material] }
            piece.position = inside
            piece.scale = small
            return (pool, piece)
        }
        let flat = [DiceBoardScars.materials(.scorch).first, DiceBoardScars.emberSteps.first].compactMap { $0 }.map { material in
            let piece = ModelEntity(mesh: DiceBoardScars.plane, materials: [material])
            piece.position = inside
            piece.scale = small
            root.addChild(piece)
            return piece
        }
        try? await Task.sleep(for: .milliseconds(200))
        for (pool, piece) in shown { pool.put(piece) }
        flat.forEach { $0.removeFromParent() }
    }

    private func placeInTrays() {
        for (slot, die) in dice {
            die.entity.position = Self.trayPosition(slot)
            die.entity.orientation = DiceCube.upright(geo: Int.random(in: 0..<6), yaw: Float.random(in: -0.5...0.5))
        }
        dice[.oa2]?.entity.isEnabled = false
        inSlots = false
    }

    // MARK: - Content

    /// The mat, with each side's dice nests drawn on it.
    func setMat(_ newMat: DiceTableMat, nests newNests: DuelHallPair) {
        guard newMat != mat || newNests != nests, felt != nil else { return }
        mat = newMat
        nests = newNests
        laying = Task { [weak self] in
            guard let texture = await Self.feltTexture(newMat, newNests), let self, self.mat == newMat, self.nests == newNests else { return }
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: UIColor(white: newMat.tint, alpha: 1), texture: .init(texture))
            material.roughness = .init(floatLiteral: 0.92)
            material.metallic = .init(floatLiteral: 0)
            self.felt?.model?.materials = [material]
        }
    }

    /// Puts the table in the scene once the engine is ready for it.
    ///
    /// RealityKit's own loader reads a picture off the main thread and behind the
    /// engine's materials, which it is still going through on the first fight.
    /// Meshes shown before it is done make the main thread wait for the rest
    /// (~540 ms, 2026-12-23), so a picture arriving is the cue to show them.
    func stageWhenReady(_ mat: DiceTableMat) {
        guard stageCue == nil else { stage(); return }
        stageCue = TextureResource.loadAsync(named: mat.asset, options: .init(semantic: .color))
            .sink(receiveCompletion: { [weak self] _ in
                MainActor.assumeIsolated { self?.stageOnceLaid() }
            }, receiveValue: { _ in })
        // A picture that never arrives must not cost the player the table.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.stage()
        }
    }

    private func stageOnceLaid() {
        Task { [weak self] in
            // The server may name another mat while the first is still being painted.
            while let laying = self?.laying {
                await laying.value
                if self?.laying == laying { break }
            }
            self?.stage()
        }
    }

    /// The board's soft shadow on whatever is behind it.
    private static func boardShade() async -> ModelEntity? {
        if shadeTexture == nil, let art = await Task.detached(priority: .userInitiated, operation: { shadePicture() }).value {
            shadeTexture = await TextureResource.made(from: art, .raw)
        }
        guard let texture = shadeTexture else { return nil }
        var material = UnlitMaterial(color: .black)
        material.blending = .transparent(opacity: .init(scale: 0.85, texture: .init(texture)))
        let w = (tableHalf.x + boardRim) * 2, d = (tableHalf.y + boardRim) * 2
        let plane = ModelEntity(mesh: .generatePlane(width: w + shadeBlur * 2, depth: d + shadeBlur * 2), materials: [material])
        plane.position = [0, boardTop - boardThickness - 0.02, 0.1]
        return plane
    }

    /// The same under every table.
    private static var shadeTexture: TextureResource?
    private nonisolated static let shadeBlur: Float = 0.5

    /// A grey mask: white is where the shade is.
    private nonisolated static func shadePicture() -> CGImage? {
        let w = (tableHalf.x + boardRim) * 2, d = (tableHalf.y + boardRim) * 2, blur = shadeBlur
        let px: CGFloat = 40   // pixels a unit: it is all blur
        let size = CGSize(width: CGFloat(w + blur * 2) * px, height: CGFloat(d + blur * 2) * px)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let full = CGRect(origin: .zero, size: size)
            UIColor.black.setFill()
            ctx.fill(full)
            ctx.cgContext.setShadow(offset: .zero, blur: CGFloat(blur) * px * 0.9, color: UIColor.white.cgColor)
            UIColor.white.setFill()
            ctx.fill(full.insetBy(dx: CGFloat(blur) * px, dy: CGFloat(blur) * px))
        }.cgImage
    }

    /// The table is in the scene; the opening curtain waits for it.
    private(set) var isStaged = false

    private func stage() {
        guard !isStaged, let view = arView else { return }
        isStaged = true
        view.scene.addAnchor(root)
    }

    /// Where the mat goes: the view minus the header above it and the buttons below.
    /// Negative left/right let the mat run to (just past) the screen edges.
    func setFrameInsets(_ insets: UIEdgeInsets) {
        guard insets != frameInsets else { return }
        frameInsets = insets
        fitBudget = 60   // re-frame; the view stays visible if it already was
    }

    /// Face art for every die; `runeAssets(slot)` lists the rune asset per server face,
    /// `look(slot)` the owner's skin and class emblems.
    func refreshFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook = { _ in .default }) {
        for (slot, die) in dice {
            let runes = runeAssets(slot)
            die.setFaces(look: look(slot)) { serverFace in runes.indices.contains(serverFace) ? runes[serverFace] : nil }
        }
    }

    /// Paints the faces `refreshFaces` is about to ask for off the main thread.
    func prepareFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook) async {
        var faces: Set<DiceFaceArt.Face> = []
        for (slot, die) in dice {
            let runes = runeAssets(slot), look = look(slot)
            for face in 0..<6 {
                faces.insert(.init(kind: die.kind, serverFace: face,
                                   runeAsset: runes.indices.contains(face) ? runes[face] : nil, look: look))
            }
        }
        await DiceFaceArt.prepare(faces)
    }

    /// The last couple of felt textures, so the next fight on the same mat
    /// skips the 1024 px render and the GPU upload. Kept small: each is ~6 MB.
    private static var feltTextureCache: [(mat: DiceTableMat, nests: DuelHallPair, texture: TextureResource)] = []
    private static let feltTextureCacheLimit = 2

    private static func feltTexture(_ mat: DiceTableMat, _ nests: DuelHallPair) async -> TextureResource? {
        if let i = feltTextureCache.firstIndex(where: { $0.mat == mat && $0.nests == nests }) {
            let hit = feltTextureCache.remove(at: i)
            feltTextureCache.append(hit)
            return hit.texture
        }
        guard let image = await Task.detached(priority: .userInitiated, operation: { feltImage(mat, nests).cgImage }).value,
              let texture = await TextureResource.made(from: image, .color) else { return nil }
        feltTextureCache.append((mat, nests, texture))
        if feltTextureCache.count > feltTextureCacheLimit { feltTextureCache.removeFirst() }
        return texture
    }

    /// The mat with the four nests and a soft vignette baked in.
    private nonisolated static func feltImage(_ mat: DiceTableMat, _ nests: DuelHallPair) -> UIImage {
        let w: CGFloat = 1024
        let h = (w * CGFloat(tableHalf.y / tableHalf.x)).rounded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { ctx in
            let rect = CGRect(x: 0, y: 0, width: w, height: h)
            UIColor(DarkFantasyTheme.bgSecondary).setFill()
            ctx.fill(rect)
            UIImage(named: mat.asset)?.draw(in: rect)
            let cg = ctx.cgContext
            let colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.35).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawRadialGradient(gradient, startCenter: CGPoint(x: w / 2, y: h / 2), startRadius: h * 0.2,
                                      endCenter: CGPoint(x: w / 2, y: h / 2), endRadius: h * 0.7, options: .drawsAfterEndLocation)
            }
            // Each side's dice lie in the nests of its hall. The picture's opening is
            // two thirds of its side, so a die has its border all round.
            let side = CGFloat(DiceCube.edge * 1.72 / (tableHalf.x * 2)) * w
            let mineArt = DuelHallArt.nest(nests.mine), foeArt = DuelHallArt.nest(nests.foe)
            for slot in [Slot.pa, .pd, .oa, .od] {
                let p = slotPosition(slot)
                let c = CGPoint(x: CGFloat((p.x + tableHalf.x) / (tableHalf.x * 2)) * w,
                                y: CGFloat((p.z + tableHalf.y) / (tableHalf.y * 2)) * h)
                let mine = slot == .pa || slot == .pd
                let bed = side * 0.72
                let hole = UIBezierPath(roundedRect: CGRect(x: c.x - bed / 2, y: c.y - bed / 2, width: bed, height: bed),
                                        cornerRadius: bed * 0.14)
                UIColor.black.withAlphaComponent(0.5).setFill()
                hole.fill()
                // Gold light in yours, red in theirs.
                let ink = mine ? UIColor(red: 0.95, green: 0.75, blue: 0.35, alpha: 1) : UIColor(red: 0.85, green: 0.22, blue: 0.16, alpha: 1)
                let light = [ink.withAlphaComponent(0).cgColor, ink.withAlphaComponent(0.4).cgColor] as CFArray
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: light, locations: [0.45, 1]) {
                    cg.saveGState()
                    hole.addClip()
                    cg.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: bed * 0.68,
                                          options: .drawsAfterEndLocation)
                    cg.restoreGState()
                }
                (mine ? mineArt : foeArt)?.draw(in: CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side))
            }
        }
    }

    // MARK: - Round throw

    /// Round start: dice back to the trays, wait for the player's throw (or
    /// throw for them on `auto` / after a few idle seconds), play it, slide
    /// the dice into their slots. Returns when they rest there.
    func throwRound(roll: DiceRollView, auto: Bool, idle: Double = 7) async {
        // Dice already in the hand (picked up early, see `armEarly`) stay there.
        let inHand = hold != nil || queuedFlick != nil
        if !inHand, inSlots || dice.values.contains(where: { $0.entity.isEnabled && $0.entity.position.y > Self.half + 0.05 }) {
            await collect()
        }
        overlay.labelsVisible = false
        overlay.awaitingThrow = true
        pendingRound = PendingRound(roll: roll)
        autoThrowAt = clock + (auto ? 0.45 : idle)
        publishOverlay(force: true)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            roundWaiter = cont
            if let flick = queuedFlick {
                queuedFlick = nil
                performThrow(angle: flick.angle, speed: flick.speed)
            }
        }
    }

    /// The first round's dice can be picked up and shaken while the server
    /// is still rolling them (`/pvp/match/start` in flight), so the fight
    /// opens on the player's own gesture instead of a wait. A flick before
    /// the roll arrives keeps the dice rattling in the hand; `throwRound`
    /// throws them the moment it has the faces.
    func armEarly() {
        guard pendingRound == nil, roundWaiter == nil, !overlay.awaitingThrow, !inSlots else { return }
        overlay.labelsVisible = false
        overlay.awaitingThrow = true
        autoThrowAt = nil
        publishOverlay(force: true)
    }

    /// The curtain just opened: the idle count starts now, not when the roll
    /// came in behind it.
    func restartIdleCount(_ idle: Double) {
        guard overlay.awaitingThrow, hold == nil, autoThrowAt != nil else { return }
        autoThrowAt = clock + idle
    }

    /// AUTO pressed while the dice wait in the tray.
    func throwNow() {
        guard overlay.awaitingThrow, hold == nil else { return }
        autoThrowAt = clock
    }

    private func autoThrow() {
        performThrow(angle: Float.random(in: -18...18), speed: Float.random(in: 8...11))
    }

    private func performThrow(angle: Float, speed: Float) {
        guard let round = pendingRound else {
            // Flicked before the roll came in: rattle on until `throwRound`.
            if hold != nil { queuedFlick = (angle, speed) }
            return
        }
        pendingRound = nil
        autoThrowAt = nil
        overlay.awaitingThrow = false
        overlay.holding = false
        hold = nil
        SFXManager.shared.play(.diceShake)

        let roll = round.roll
        let targets: [Slot: Int] = [.pa: roll.p.a, .pd: roll.p.d, .oa: roll.o.a, .od: roll.o.d]
        guard let clip = DiceThrowLibrary.shared.pickThrow(angle: angle, speed: speed) else {
            // No baked data — drop the dice straight into their slots.
            Task { [weak self] in
                await self?.dropIn(targets: targets)
                await self?.finishRound(roll: roll)
            }
            return
        }
        let movers = Self.clipSlots.compactMap { dice[$0] }
        let geoTargets = Self.clipSlots.map { DiceCube.geoFace[clamp(targets[$0] ?? 0)] }
        let playback = Playback(clip: clip, dice: movers, targets: geoTargets)
        playback.onDone = { [weak self] in
            Task { await self?.finishRound(roll: roll) }
        }
        playbacks.append(playback)
    }

    private func finishRound(roll: DiceRollView) async {
        await arrange(roll: roll)
        if let a2 = roll.o.a2 { await dropSecondAttack(face: a2) }
        inSlots = true
        // The runes that came up flare: seen before anything is read.
        for slot in dice.keys { flare(slot) }
        overlay.labelsVisible = true
        publishOverlay(force: true)
        roundWaiter?.resume()
        roundWaiter = nil
    }

    private func arrange(roll: DiceRollView) async {
        let jobs: [(Slot, Int)] = [(.pa, roll.p.a), (.od, roll.o.d), (.oa, roll.o.a), (.pd, roll.p.d)]
        await withTaskGroup(of: Void.self) { group in
            for (i, job) in jobs.enumerated() {
                group.addTask { @MainActor [weak self] in
                    guard let self, let die = self.dice[job.0] else { return }
                    await self.wait(Double(i) * 0.07)
                    await self.glide(die, to: Self.slotPosition(job.0),
                                     rotation: DiceCube.upright(geo: DiceCube.geoFace[self.clamp(job.1)]),
                                     duration: 0.43, arc: 0.5)
                }
            }
        }
    }

    /// Fallback with no throw data: each die drops from above onto its face.
    private func dropIn(targets: [Slot: Int]) async {
        await withTaskGroup(of: Void.self) { group in
            for (i, slot) in Self.clipSlots.enumerated() {
                group.addTask { @MainActor [weak self] in
                    guard let self, let die = self.dice[slot] else { return }
                    let end = Self.slotPosition(slot)
                    die.entity.position = end + [0, 2.4, 0]
                    die.entity.orientation = simd_quatf(angle: Float.random(in: 0...6), axis: simd_normalize(SIMD3<Float>.random(in: -1...1) + [0, 0.01, 0]))
                    let q0 = die.entity.orientation
                    let q1 = DiceCube.upright(geo: DiceCube.geoFace[self.clamp(targets[slot] ?? 0)])
                    await self.wait(Double(i) * 0.08)
                    await self.tween(0.42, ease: Ease.inQuad) { k in
                        die.entity.position = end + [0, 2.4 * (1 - k), 0]
                        die.entity.orientation = simd_slerp(q0, q1, k)
                    }
                    self.impactFeedback(4.5, kind: .felt)
                }
            }
        }
    }

    /// Boss phase 2: the second attack die drops in beside the first.
    private func dropSecondAttack(face: Int) async {
        guard let die = dice[.oa2] else { return }
        let end = Self.slotPosition(.oa2)
        die.entity.isEnabled = true
        die.entity.position = end + [0, 2.2, 0]
        let q0 = simd_quatf(angle: 2.4, axis: simd_normalize(SIMD3<Float>(0.4, 1, 0.7)))
        let q1 = DiceCube.upright(geo: DiceCube.geoFace[clamp(face)])
        await tween(0.4, ease: Ease.inQuad) { k in
            die.entity.position = end + [0, 2.2 * (1 - k), 0]
            die.entity.orientation = simd_slerp(q0, q1, k)
        }
        impactFeedback(5, kind: .felt)
        await tween(0.16) { k in die.entity.position = end + [0, 0.12 * sin(Float.pi * k), 0] }
    }

    /// Everything back to the trays (round end).
    func collect() async {
        overlay.labelsVisible = false
        inSlots = false
        await withTaskGroup(of: Void.self) { group in
            for (i, slot) in [Slot.pa, .pd, .oa, .od].enumerated() {
                group.addTask { @MainActor [weak self] in
                    guard let self, let die = self.dice[slot] else { return }
                    die.glow(face: nil, amount: 0)
                    await self.wait(Double(i) * 0.06)
                    await self.glide(die, to: Self.trayPosition(slot),
                                     rotation: DiceCube.upright(geo: Int.random(in: 0..<6), yaw: Float.random(in: -0.4...0.4)),
                                     duration: 0.42, arc: 0.7)
                }
            }
            group.addTask { @MainActor [weak self] in
                guard let self, let die = self.dice[.oa2], die.entity.isEnabled else { return }
                let p0 = die.entity.position
                await self.tween(0.3) { k in die.entity.position = p0 + [0, 1.5 * k, -1.2 * k] }
                die.entity.isEnabled = false
            }
        }
    }

    // MARK: - Focus actions

    /// Reroll starts before the server answers: the die jumps at once and the
    /// face is fixed in the air by `landHop`.
    func beginHop(_ slot: Slot) {
        guard let die = dice[slot], let hop = DiceThrowLibrary.shared.randomHop() else { return }
        let base = die.entity.position
        let clip = hop.translated(by: [base.x, base.y - Self.half * die.entity.scale.x, base.z])
        let playback = Playback(clip: clip, dice: [die], targets: [nil], slot: slot)
        playbacks.removeAll { $0.slot == slot }
        playbacks.append(playback)
        SFXManager.shared.play(.diceShake)
    }

    /// The server's face for a hop started with `beginHop`. Returns once the
    /// die is back in its slot showing it.
    func landHop(_ slot: Slot, face: Int) async {
        let geo = DiceCube.geoFace[clamp(face)]
        guard let die = dice[slot], let playback = playbacks.first(where: { $0.slot == slot }) else {
            if let die = dice[slot] { await settle(die, slot: slot, geo: geo) }
            return
        }
        playback.setTarget(0, geo: geo)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            if playback.isFinished { cont.resume() } else { hopWaiters[slot] = cont }
        }
        await settle(die, slot: slot, geo: geo)
    }

    func reroll(_ slot: Slot, face: Int) async {
        beginHop(slot)
        await landHop(slot, face: face)
    }

    /// Set a face: the die lifts, turns over in the air and drops back.
    func setFace(_ slot: Slot, face: Int) async {
        guard let die = dice[slot] else { return }
        let p0 = die.entity.position, q0 = die.entity.orientation
        let q1 = DiceCube.upright(geo: DiceCube.geoFace[clamp(face)])
        SFXManager.shared.play(.diceShake)
        await tween(0.2) { k in die.entity.position = p0 + [0, 0.95 * k, 0] }
        await tween(0.46) { k in
            let spin = simd_quatf(angle: (1 - k) * Float.pi * 2, axis: [0, 1, 0])
            die.entity.orientation = spin * simd_slerp(q0, q1, k)
        }
        await tween(0.17, ease: Ease.inQuad) { k in die.entity.position = p0 + [0, 0.95 * (1 - k), 0] }
        impactFeedback(4, kind: .felt)
        flare(slot)
    }

    private func settle(_ die: DieEntity, slot: Slot, geo: Int) async {
        await glide(die, to: Self.slotPosition(slot), rotation: DiceCube.upright(geo: geo), duration: 0.34, arc: 0.35)
        flare(slot)
    }

    // MARK: - Clash

    /// The attack die lunges at the defender's guard die and comes back.
    /// `outcome`: crit | hit | pierce | blocked | miss (server strike result).
    func lunge(from slot: Slot, outcome: String) async {
        guard let attacker = dice[slot] else { return }
        let guardSlot: Slot = slot == .pa ? .od : .pd
        guard let guardDie = dice[guardSlot] else { return }
        let start = attacker.entity.position
        let target = guardDie.entity.position
        var dir = target - start
        dir.y = 0
        dir = simd_length(dir) > 0.001 ? simd_normalize(dir) : [0, 0, slot == .pa ? -1 : 1]
        let tiltAxis = simd_normalize(simd_cross([0, 1, 0], dir))
        let q0 = attacker.entity.orientation
        let lifted = start + [0, 0.6, 0] - dir * 0.18
        let contact = target - dir * (DiceCube.edge * 1.02) + [0, 0.18, 0]

        // Contact lands with the VM's strike VFX (~0.18 s after the lunge starts).
        await tween(0.1) { k in
            attacker.entity.position = simd_mix(start, lifted, SIMD3(repeating: k))
            attacker.entity.orientation = simd_quatf(angle: -0.35 * k, axis: tiltAxis) * q0
        }
        await tween(0.09, ease: Ease.inQuad) { k in
            attacker.entity.position = simd_mix(lifted, contact, SIMD3(repeating: k))
            attacker.entity.orientation = simd_quatf(angle: -0.35 + 0.75 * k, axis: tiltAxis) * q0
        }
        let blocked = outcome == "blocked"
        if outcome != "miss" {
            impactFeedback(blocked ? 7 : 5, kind: .die)
            let g0 = guardDie.entity.orientation
            let amount: Float = blocked ? 0.12 : 0.32
            Task { [weak self] in
                await self?.tween(0.38, ease: Ease.linear) { k in
                    guardDie.entity.orientation = simd_quatf(angle: sin(k * Float.pi * 3) * (1 - k) * amount, axis: tiltAxis) * g0
                }
            }
        }
        let back = attacker.entity.position, qBack = attacker.entity.orientation
        await tween(0.33) { k in
            attacker.entity.position = simd_mix(back, start, SIMD3(repeating: k)) + [0, sin(Float.pi * k) * 0.25, 0]
            attacker.entity.orientation = simd_slerp(qBack, q0, k)
        }
        impactFeedback(2.5, kind: .felt)
    }

    // MARK: - Strikes at the portraits (duel, Hearthstone layout — Art 2026-12-11)
    //
    // The defender's guard die leaps onto their portrait and becomes a shield; the
    // attacker's strike die winds up and flies across the whole board into that
    // portrait; then both hop home. `target` is a point in window coordinates.

    /// The guard die that answers `attacker`.
    static func guardSlot(against attacker: Slot) -> Slot {
        attacker == .pa ? .od : .pd
    }

    /// Step 1: the guard die flies to the portrait and disappears behind it (the
    /// shield takes over in SwiftUI).
    func raiseGuard(against attacker: Slot, to target: CGPoint) async {
        let slot = Self.guardSlot(against: attacker)
        guard let die = dice[slot], let to = worldAt(window: target, height: 0.9) else { return }
        strikeHomes[slot] = (die.entity.position, die.entity.orientation)
        await fly(die, to: to, duration: 0.34, lift: 0.9, turns: 1)
        die.entity.isEnabled = false
        impactFeedback(2, kind: .felt)
    }

    /// Step 2: the strike die winds up, then flies end over end into the portrait.
    /// `hidesDie`: the spirit of its rune has swelled out of it and flies in its place
    /// (`RuneFlightLayer`). Returns at the moment of impact.
    func throwStrike(from slot: Slot, to target: CGPoint, hidesDie: Bool) async {
        guard let die = dice[slot], let to = worldAt(window: target, height: 1.05) else { return }
        let home = die.entity.position
        strikeHomes[slot] = (home, die.entity.orientation)
        let up = home + [0, 0.55, 0]
        await tween(MotionConstants.strikeWindup) { k in die.entity.position = simd_mix(home, up, SIMD3(repeating: k)) }
        if hidesDie { die.entity.isEnabled = false }
        await fly(die, to: to, duration: MotionConstants.strikeFlight, lift: 1.5, turns: 2.25)
        impactFeedback(7, kind: .die)
    }

    /// Step 3: the guard die drops back out of the portrait and both dice hop home.
    func returnHome(attacker slot: Slot, from target: CGPoint) async {
        let guardSlot = Self.guardSlot(against: slot)
        if let die = dice[guardSlot], let at = worldAt(window: target, height: 0.9) {
            die.entity.position = at
            die.entity.isEnabled = true
        }
        // It flew unseen when its rune's spirit went instead.
        dice[slot]?.entity.isEnabled = true
        await withTaskGroup(of: Void.self) { group in
            for (s, duration) in [(slot, 0.44), (guardSlot, 0.48)] {
                group.addTask { @MainActor [weak self] in
                    guard let self, let die = self.dice[s], let home = self.strikeHomes[s] else { return }
                    await self.hop(die, to: home.position, rotation: home.orientation, duration: duration)
                }
            }
        }
        strikeHomes[slot] = nil
        strikeHomes[guardSlot] = nil
        impactFeedback(2.5, kind: .felt)
    }

    /// A crit lands: the camera jolts and settles.
    func shake(_ amount: Float = 0.45) {
        guard GraphicsLoad.shakes else { return }
        camShake = max(camShake, amount)
    }

    // MARK: - Blood on the board (Art, 2026-12-16/17)

    /// A hit lands on the portrait at `target` (window coordinates): drops spray from
    /// it back across the board and a splat lands under it. Every drop that lands
    /// leaves a stain; the stains stay until the fight is over.
    func bloodSpray(at target: CGPoint, crit: Bool) {
        guard let from = worldAt(window: target, height: 0.9) else { return }
        var dir = SIMD3<Float>(-from.x, 0, -from.z)   // toward the middle of the board
        dir = simd_length(dir) > 0.001 ? simd_normalize(dir) : [0, 0, from.z > 0 ? -1 : 1]
        let base = atan2(dir.z, dir.x)
        for _ in 0..<(crit ? 44 : 24) {
            let a = base + Float.random(in: -0.5...0.5) * (crit ? 1.6 : 1.15)
            let speed = Float.random(in: 2.2...(crit ? 7.8 : 5.6))
            let size = Float.random(in: 0.025...0.06) * (crit ? 1.3 : 1)
            let drop = bloodDrops.take()
            drop.scale = SIMD3(repeating: size)
            drop.position = from + SIMD3<Float>.random(in: -0.12...0.12)
            drops.append(BloodDrop(entity: drop, velocity: [cos(a) * speed, Float.random(in: 0.6...3.4), sin(a) * speed], size: size))
        }
        let land = Self.onBoard(from + dir * (crit ? 0.95 : 0.65), inset: crit ? 0.8 : 0.5)
        stain(x: land.x, z: land.z, size: crit ? 2.3 : 1.4, angle: atan2(-dir.z, dir.x), big: true)
    }

    /// The nearest point of the board that keeps `inset` to its edge: a stain or a
    /// scar hanging over it would float in front of the hall.
    private static func onBoard(_ p: SIMD3<Float>, inset: Float) -> SIMD3<Float> {
        let x = tableHalf.x - inset, z = tableHalf.y - inset
        return [max(-x, min(x, p.x)), p.y, max(-z, min(z, p.z))]
    }

    private static func isOverBoard(_ p: SIMD3<Float>) -> Bool {
        abs(p.x) < tableHalf.x + boardRim && abs(p.z) < tableHalf.y + boardRim
    }

    /// One splat on the felt, growing in.
    private func stain(x: Float, z: Float, size: Float, angle: Float, big: Bool) {
        guard let art = DiceBloodSplat.any(big: big) else { return }
        let half = Self.tableHalf
        let onMat = abs(x) < half.x && abs(z) < half.y
        let entity = bloodStains.take()
        entity.model?.materials = [art.material]
        entity.position = [x, (onMat ? 0.002 : -0.046) + Float(stains.count) * 0.00002, z]
        // Along the throw, give or take a little, so no two stains of one shape match.
        entity.orientation = simd_quatf(angle: angle + Float.random(in: -0.35...0.35), axis: [0, 1, 0])
        let stretch: Float = big ? Float.random(in: 0.85...1.1) : Float.random(in: 0.6...0.9)
        let size = size * (big ? Float.random(in: 0.85...1.2) : 1)
        entity.scale = [size * 0.3, 1, size * 0.3 * stretch]
        stains.append(entity)
        tweens.append(Tween(start: clock, duration: big ? 0.17 : 0.09, ease: Ease.out, step: { k in
            let s = size * (0.3 + 0.7 * k)
            entity.scale = [s, 1, s * stretch]
        }, done: nil))
        if stains.count > Self.maxStains {
            bloodStains.put(stains.removeFirst())
        }
    }

    private func updateBlood(_ dt: Float) {
        guard !drops.isEmpty else { return }
        for i in drops.indices.reversed() {
            drops[i].velocity.y -= 16 * dt
            drops[i].entity.position += drops[i].velocity * dt
            let p = drops[i].entity.position
            guard p.y <= 0.01 else { continue }
            guard Self.isOverBoard(p) else {
                // Past the edge it falls out of sight.
                if p.y < -2 {
                    bloodDrops.put(drops[i].entity)
                    drops.remove(at: i)
                }
                continue
            }
            let v = drops[i].velocity
            let speed = simd_length(SIMD2<Float>(v.x, v.z))
            let spot = Self.onBoard(p, inset: 0.12)
            stain(x: spot.x, z: spot.z, size: drops[i].size * Float.random(in: 4.5...7.5) * (1 + speed * 0.07),
                  angle: atan2(-v.z, v.x), big: false)
            bloodDrops.put(drops[i].entity)
            drops.remove(at: i)
        }
    }

    /// The board is clean again (the fight is over).
    func clearBlood() {
        drops.forEach { bloodDrops.put($0.entity) }
        drops.removeAll()
        stains.forEach { bloodStains.put($0) }
        stains.removeAll()
        debris.forEach { ($0.tooth ? teeth : woodChips).put($0.entity) }
        debris.removeAll()
        restingDebris.forEach { ($0.tooth ? teeth : woodChips).put($0.piece) }
        restingDebris.removeAll()
        scars.forEach { $0.removeFromParent() }
        scars.removeAll()
    }

    // MARK: - What else a blow leaves (Art, 2026-12-21)

    /// The board's surface at a point: the felt, or the wood past the mat.
    private func surfaceY(x: Float, z: Float) -> Float {
        let half = Self.tableHalf
        return abs(x) < half.x && abs(z) < half.y ? 0 : Self.boardTop
    }

    /// A blow that went through lands at `target`: wood chips fly off the board
    /// (charred ones after fire or lightning), a crit that draws blood knocks
    /// out teeth, and an element blow scars the board under the portrait.
    /// Returns how many teeth flew, so the caller can time their clatter.
    @discardableResult
    func boardHit(at target: CGPoint, element: DiceStrikeElement, crit: Bool) -> Int {
        guard let from = worldAt(window: target, height: 0.9) else { return 0 }
        var dir = SIMD3<Float>(-from.x, 0, -from.z)
        dir = simd_length(dir) > 0.001 ? simd_normalize(dir) : [0, 0, from.z > 0 ? -1 : 1]
        let base = atan2(dir.z, dir.x)
        let charred = element == .fire || element == .bolt
        let chips = crit ? Int.random(in: 9...13) : Int.random(in: 5...8)
        for _ in 0..<chips {
            let length = Float.random(in: 0.1...0.26)
            let material = charred && Bool.random() ? DiceBoardScars.charMaterial
                : DiceBoardScars.woodMaterials.randomElement() ?? DiceBoardScars.charMaterial
            let chip = woodChips.take()
            chip.model?.materials = [material]
            chip.scale = [length, length, length * Float.random(in: 0.7...1.3)]
            launch(chip, from: from, base: base, crit: crit, rest: length * 0.08, tooth: false)
        }
        let knocked = crit && element == .blood ? Int.random(in: 2...4) : 0
        for _ in 0..<knocked {
            let size = Float.random(in: 0.075...0.1)
            let tooth = teeth.take()
            tooth.model?.materials = [DiceBoardScars.toothMaterials.randomElement() ?? DiceBoardScars.charMaterial]
            tooth.scale = SIMD3(repeating: size)
            launch(tooth, from: from, base: base, crit: true, rest: size * 0.425, tooth: true)
        }
        if let kind = DiceBoardScars.Kind(element: element) {
            let land = Self.onBoard(from + dir * (crit ? 0.8 : 0.55), inset: crit ? 0.7 : 0.5)
            scar(kind, x: land.x, z: land.z, size: crit ? 1.9 : 1.35)
        }
        return knocked
    }

    private func launch(_ piece: ModelEntity, from: SIMD3<Float>, base: Float, crit: Bool, rest: Float, tooth: Bool) {
        let a = base + Float.random(in: -0.7...0.7) * (crit ? 1.5 : 1.1)
        let speed = Float.random(in: 1.6...(crit ? 5.2 : 3.8))
        piece.position = from + SIMD3<Float>.random(in: -0.1...0.1)
        piece.orientation = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: simd_normalize(SIMD3<Float>.random(in: -1...1) + [0, 0.01, 0]))
        debris.append(Debris(entity: piece, velocity: [cos(a) * speed, Float.random(in: 1.2...4.2), sin(a) * speed],
                             spinAxis: simd_normalize(SIMD3<Float>.random(in: -1...1) + [0.01, 0, 0]),
                             spin: Float.random(in: 9...22) * (Bool.random() ? 1 : -1), rest: rest, bounces: 0, tooth: tooth))
    }

    private func updateDebris(_ dt: Float) {
        guard !debris.isEmpty else { return }
        for i in debris.indices.reversed() {
            debris[i].velocity.y -= 16 * dt
            let e = debris[i].entity
            e.position += debris[i].velocity * dt
            e.orientation = simd_quatf(angle: debris[i].spin * dt, axis: debris[i].spinAxis) * e.orientation
            guard Self.isOverBoard(e.position) else {
                if e.position.y < -2 {
                    (debris[i].tooth ? teeth : woodChips).put(e)
                    debris.remove(at: i)
                }
                continue
            }
            let floor = surfaceY(x: e.position.x, z: e.position.z) + debris[i].rest
            guard e.position.y <= floor, debris[i].velocity.y < 0 else { continue }
            e.position.y = floor
            if debris[i].bounces < 2, -debris[i].velocity.y > 1.4 {
                // A hop off the board, slower each time; teeth bounce higher than wood.
                debris[i].velocity.y *= debris[i].tooth ? -0.45 : -0.3
                debris[i].velocity.x *= 0.55
                debris[i].velocity.z *= 0.55
                debris[i].spin *= 0.5
                debris[i].bounces += 1
                continue
            }
            // It settles: lie flat, keep the way it was turned on the board.
            let yaw = Float.random(in: 0...(2 * .pi))
            let flat = simd_quatf(angle: yaw, axis: [0, 1, 0])
            let from = e.orientation
            tweens.append(Tween(start: clock, duration: 0.09, ease: Ease.out, step: { k in
                e.orientation = simd_slerp(from, flat, k)
            }, done: nil))
            restingDebris.append((e, debris[i].tooth))
            debris.remove(at: i)
            if restingDebris.count > Self.maxDebris {
                let oldest = restingDebris.removeFirst()
                (oldest.tooth ? teeth : woodChips).put(oldest.piece)
            }
        }
    }

    /// One scar on the board, growing in; a burn also glows at its rim and cools.
    private func scar(_ kind: DiceBoardScars.Kind, x: Float, z: Float, size: Float) {
        guard let art = DiceBoardScars.materials(kind).randomElement() else { return }
        let y = surfaceY(x: x, z: z) + 0.0012 + Float(scars.count) * 0.00002   // under the blood (0.002)
        let entity = ModelEntity(mesh: DiceBoardScars.plane, materials: [art])
        entity.position = [x, y, z]
        entity.orientation = simd_quatf(angle: Float.random(in: 0...(2 * .pi)), axis: [0, 1, 0])
        let size = size * Float.random(in: 0.88...1.12)
        entity.scale = [size * 0.4, 1, size * 0.4]
        root.addChild(entity)
        scars.append(entity)
        tweens.append(Tween(start: clock, duration: kind == .frost ? 0.32 : 0.2, ease: Ease.out, step: { k in
            let s = size * (0.4 + 0.6 * k)
            entity.scale = [s, 1, s]
        }, done: nil))
        if scars.count > Self.maxScars {
            scars.removeFirst().removeFromParent()
        }
        let steps = DiceBoardScars.emberSteps
        guard kind == .scorch || kind == .bolt, let hot = steps.first else { return }
        let rim = ModelEntity(mesh: DiceBoardScars.plane, materials: [hot])
        rim.position = [x, y + 0.0004, z]
        rim.scale = [size * 0.75, 1, size * 0.75]
        root.addChild(rim)
        var shown = 0
        tweens.append(Tween(start: clock, duration: 1.4, ease: Ease.linear, step: { k in
            // Cools in steps: swap to the next dimmer ring only when it changes.
            let step = min(steps.count - 1, Int(k * k * Float(steps.count)))
            if step != shown {
                shown = step
                rim.model?.materials = [steps[step]]
            }
            let s = size * (0.75 + 0.2 * k)
            rim.scale = [s, 1, s]
        }, done: { rim.removeFromParent() }))
    }

    /// Slot names and plaques go while the dice are in the air.
    func hideLabels() {
        overlay.labelsVisible = false
    }

    /// A thrown die: a high arc, spinning end over end, speeding up into the target.
    private func fly(_ die: DieEntity, to end: SIMD3<Float>, duration: Double, lift: Float, turns: Float) async {
        let p0 = die.entity.position, q0 = die.entity.orientation
        var ctrl = simd_mix(p0, end, SIMD3(repeating: 0.45))
        ctrl.y = max(p0.y, end.y) + lift
        var flat = end - p0
        flat.y = 0
        let axis = simd_length(flat) > 0.001 ? simd_normalize(simd_cross([0, 1, 0], simd_normalize(flat))) : SIMD3<Float>(1, 0, 0)
        await tween(duration, ease: Ease.inQuad) { k in
            let a = (1 - k) * (1 - k), b = 2 * (1 - k) * k, c = k * k
            die.entity.position = a * p0 + b * ctrl + c * end
            die.entity.orientation = (simd_quatf(angle: turns * 2 * .pi * k, axis: axis) * q0).normalized
        }
    }

    private func hop(_ die: DieEntity, to end: SIMD3<Float>, rotation: simd_quatf, duration: Double) async {
        let p0 = die.entity.position, q0 = die.entity.orientation
        await tween(duration) { k in
            die.entity.position = simd_mix(p0, end, SIMD3(repeating: k)) + [0, sin(Float.pi * k) * 0.9, 0]
            die.entity.orientation = simd_slerp(q0, rotation, k)
        }
    }

    /// The point `height` above the table that sits under a window point.
    private func worldAt(window point: CGPoint, height: Float) -> SIMD3<Float>? {
        guard let view = arView else { return nil }
        let local = view.convert(point, from: nil)
        guard let ray = view.ray(through: local), abs(ray.direction.y) > 0.0001 else { return nil }
        let t = (height - ray.origin.y) / ray.direction.y
        guard t > 0 else { return nil }
        return ray.origin + ray.direction * t
    }

    /// Rune fired — the face on top flashes.
    func pulse(_ slot: Slot) {
        guard let die = dice[slot], die.entity.isEnabled else { return }
        let geo = DiceCube.landedFace(die.entity.orientation)
        // A rune keeps some of its light afterwards. A bare face (Stance) has none of its
        // own: a softer flash, and nothing stays, or the picture under it is lost.
        let hasRune = die.sign(on: geo) != nil
        let peak: Float = hasRune ? 1.6 : 0.9, rest: Float = hasRune ? 0.3 : 0
        Task { [weak self] in
            await self?.tween(0.7, ease: Ease.linear) { k in
                die.glow(face: geo, amount: k < 0.3 ? k / 0.3 * peak : peak - (k - 0.3) / 0.7 * (peak - rest))
            }
        }
    }

    /// The same flash when a face with a rune has just come up; a bare one stays as it is.
    private func flare(_ slot: Slot) {
        guard let die = dice[slot], die.sign(on: DiceCube.landedFace(die.entity.orientation)) != nil else { return }
        pulse(slot)
    }

    // MARK: - A rune's light

    /// One soft disc for all, black to white: the material gives it the colour.
    private static var poolMask: TextureResource?

    private static func preparePool() async {
        guard poolMask == nil, let disc = await Task.detached(priority: .userInitiated, operation: { poolDisc() }).value else { return }
        poolMask = await TextureResource.made(from: disc, .raw)
    }

    private nonisolated static func poolDisc() -> CGImage? {
        let side: CGFloat = 128
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let steps: [(CGFloat, CGFloat)] = [(0, 1), (0.42, 0.85), (0.6, 0.38), (0.8, 0.1), (1, 0)]
            guard let fade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                        colors: steps.map { UIColor(white: $0.1, alpha: 1).cgColor } as CFArray,
                                        locations: steps.map(\.0)) else { return }
            let mid = CGPoint(x: side / 2, y: side / 2)
            ctx.cgContext.drawRadialGradient(fade, startCenter: mid, startRadius: 0, endCenter: mid, endRadius: side / 2, options: [])
        }.cgImage
    }

    private static var poolMaterials: [DiceRunePower: UnlitMaterial] = [:]

    private static func poolMaterial(_ power: DiceRunePower) -> UnlitMaterial? {
        if let done = poolMaterials[power] { return done }
        guard let mask = poolMask else { return nil }
        var material = UnlitMaterial(color: power.color)
        material.blending = .transparent(opacity: .init(scale: 0.7, texture: .init(mask)))
        poolMaterials[power] = material
        return material
    }

    /// The face on top breathes; its light lies on the felt under the die and goes out
    /// as the die leaves the table.
    private func updateRuneLight() {
        breathCount += 1
        let isBeat = breathCount % 3 == 0   // materials are swapped 20 times a second, no more
        for (index, slot) in [Slot.pa, .pd, .oa, .od, .oa2].enumerated() {
            guard let die = dice[slot], let pool = pools[slot] else { continue }
            let top = DiceCube.landedFace(die.entity.orientation)
            let size = die.entity.scale.x
            let lift = die.entity.position.y - Self.half * size
            let near = max(0, 1 - max(0, lift) / 0.7)
            guard die.entity.isEnabled, near > 0.02, let sign = die.sign(on: top) else {
                pool.isEnabled = false
                continue
            }
            let breath = UIAccessibility.isReduceMotionEnabled ? 0 : sin(Float(clock) * 2.4 + Float(index) * 1.3)
            if isBeat { die.breathe(top, breath) }
            if die.poolPower != sign.power || pool.model?.materials.isEmpty != false {
                guard let material = Self.poolMaterial(sign.power) else { continue }
                pool.model?.materials = [material]
                die.poolPower = sign.power
            }
            pool.isEnabled = true
            // Under the scars and the blood.
            pool.position = [die.entity.position.x, 0.0006 + Float(index) * 0.00008, die.entity.position.z]
            let wide = (1.5 + 0.35 * Float(sign.strength) + 0.05 * breath + 0.3 * die.extra(top)) * size * near
            pool.scale = [wide, 1, wide]
        }
    }

    // MARK: - Touch (from SwiftUI, in the ARView's coordinates)

    func touchBegan(_ point: CGPoint) {
        touchStart = (point, clock)
        guard overlay.awaitingThrow, hold == nil, let p = handPoint(point) else { return }
        autoThrowAt = nil
        hold = Hold(point: p, samples: [(clock, p)], axes: [randomAxis(), randomAxis()], previous: p)
        overlay.holding = true
        HapticManager.light()
    }

    func touchMoved(_ point: CGPoint) {
        guard var h = hold, let p = handPoint(point) else { return }
        h.point = p
        h.samples.append((clock, p))
        h.samples.removeAll { clock - $0.0 > 0.14 }
        hold = h
    }

    func touchEnded(_ point: CGPoint) {
        defer { touchStart = nil }
        if let h = hold {
            let recent = h.samples.filter { clock - $0.0 < 0.11 }
            var v = SIMD3<Float>.zero
            if let a = recent.first, let b = recent.last, b.0 > a.0 {
                v = (b.1 - a.1) / Float(max(0.016, b.0 - a.0))
            }
            let flat = SIMD2<Float>(v.x, v.z)
            let speed = simd_length(flat)
            if speed < 1.2 || flat.y > -0.3 {
                // A drop or a pull back — toss forward instead.
                performThrow(angle: Float.random(in: -10...10), speed: max(6, min(9, speed)))
            } else {
                let angle = atan2(flat.x, -flat.y) * 180 / .pi
                performThrow(angle: angle, speed: speed * 0.9)
            }
            return
        }
        // A tap on a die resting in its slot.
        guard overlay.labelsVisible, let start = touchStart,
              hypot(point.x - start.point.x, point.y - start.point.y) < 12,
              clock - start.time < 0.4 else { return }
        let hit = overlay.slotPoints
            .filter { dice[$0.key]?.entity.isEnabled == true }
            .min { hypot($0.value.x - point.x, $0.value.y - point.y) < hypot($1.value.x - point.x, $1.value.y - point.y) }
        if let hit, hypot(hit.value.x - point.x, hit.value.y - point.y) < overlay.dieSize * 0.9 {
            onTapDie?(hit.key)
        }
    }

    private func handPoint(_ point: CGPoint) -> SIMD3<Float>? {
        guard let ray = arView?.ray(through: point), abs(ray.direction.y) > 0.0001 else { return nil }
        let t = (Self.handHeight - ray.origin.y) / ray.direction.y
        guard t > 0 else { return nil }
        var p = ray.origin + ray.direction * t
        p.x = max(-Self.tableHalf.x + 0.6, min(Self.tableHalf.x - 0.6, p.x))
        p.z = max(-0.4, min(Self.tableHalf.y - 0.55, p.z))
        return p
    }

    private func randomAxis() -> SIMD3<Float> {
        simd_normalize(SIMD3<Float>.random(in: -1...1) + [0.001, 0.001, 0.001])
    }

    // MARK: - Frame

    private func tick(_ dt: TimeInterval) {
        let dt = min(dt, 1.0 / 20)
        clock += dt
        fitCameraIfNeeded()
        updateHold(Float(dt))
        if let at = autoThrowAt, clock >= at, hold == nil, pendingRound != nil { autoThrow() }
        for playback in playbacks { advance(playback, dt: Float(dt)) }
        playbacks.removeAll { $0.isFinished }
        runTweens()
        updateBlood(Float(dt))
        updateDebris(Float(dt))
        updateRuneLight()
        if camShake > 0 {
            camShake = max(0, camShake - Float(dt))
            placeCamera()
            camera.position += SIMD3<Float>.random(in: -1...1) * camShake * 0.25
        }
    }

    private func updateHold(_ dt: Float) {
        guard var h = hold else { return }
        let moved = simd_length(h.point - h.previous) / max(dt, 0.001)
        h.shake = h.shake * 0.9 + moved * 0.1
        // Flicked before the roll came in: the fist keeps shaking until it does.
        if queuedFlick != nil { h.shake = max(h.shake, 9) }
        h.previous = h.point
        for (i, slot) in [Slot.pa, .pd].enumerated() {
            guard let die = dice[slot] else { continue }
            let t = Float(clock)
            let target = h.point + [i == 0 ? -0.42 : 0.42, sin(t * 23 + Float(i) * 2) * 0.05, cos(t * 19 + Float(i)) * 0.04]
            let k = 1 - exp(-dt * 22)
            die.entity.position = simd_mix(die.entity.position, target, SIMD3(repeating: k))
            die.entity.orientation = (simd_quatf(angle: dt * (7 + h.shake * 0.8), axis: h.axes[i]) * die.entity.orientation).normalized
        }
        h.rattleIn -= Double(dt)
        if h.rattleIn <= 0, h.shake > 0.6 {
            SFXManager.shared.play(.diceShake)
            h.rattleIn = Double.random(in: 0.12...0.22) / Double(1 + min(h.shake, 20) * 0.04)
        }
        hold = h
    }

    private func advance(_ pb: Playback, dt: Float) {
        guard !pb.isFinished else { return }
        var limit = pb.clip.duration
        for (k, target) in pb.targets.enumerated() where target == nil {
            limit = min(limit, pb.holdTime(k))
        }
        pb.time = min(pb.time + dt, max(pb.time, limit))
        for (k, die) in pb.dice.enumerated() {
            let pose = pb.clip.pose(die: k, at: pb.time)
            let w = 1 - DiceCube.smoothstep(pb.time / 0.2)
            die.entity.position = pose.position + pb.startOffset[k] * w
            die.entity.orientation = (pose.rotation * pb.correction(k)).normalized
        }
        while pb.impactCursor < pb.clip.impacts.count, pb.clip.impacts[pb.impactCursor].t <= pb.time {
            let impact = pb.clip.impacts[pb.impactCursor]
            impactFeedback(impact.strength, kind: impact.kind)
            pb.impactCursor += 1
        }
        if pb.time >= pb.clip.duration, pb.targets.allSatisfy({ $0 != nil }) {
            pb.finish()
            if let slot = pb.slot, let waiter = hopWaiters.removeValue(forKey: slot) { waiter.resume() }
        }
    }

    private func impactFeedback(_ strength: Float, kind: DiceThrowClip.Impact.Kind) {
        if strength > 1.2, clock - lastImpactSound > 0.045 {
            lastImpactSound = clock
            // Same knock at one loudness read as a machine: a graze is quiet, a slam full.
            SFXManager.shared.play(.diceHit, level: max(0.3, min(1, strength / 7)))
        }
        if strength > 3.5, clock - lastImpactHaptic > 0.08 {
            lastImpactHaptic = clock
            if strength > 6.5 { HapticManager.medium() } else { HapticManager.light() }
        }
    }

    // MARK: - Camera fit

    /// Frames the table (rims included) inside the view. ARView.project uses
    /// the rendered camera, so this converges over a few frames; the view
    /// stays hidden until it has.
    private func fitCameraIfNeeded() {
        guard isStaged, let view = arView else { return }
        let bounds = view.bounds.size
        guard bounds.width > 20, bounds.height > 20 else { return }
        if bounds != fittedBounds {
            fittedBounds = bounds
            fitBudget = 60
            overlay.ready = false
        }
        if frameInsets != fittedInsets {
            fittedInsets = frameInsets
            fitBudget = max(fitBudget, 60)
        }
        guard fitBudget > 0 else { return }
        fitBudget -= 1
        defer {
            // Out of attempts: show the table as it is rather than never.
            if fitBudget == 0, !overlay.ready {
                overlay.ready = true
                publishOverlay(force: true)
            }
        }
        let hx = Self.tableHalf.x + Self.lip, hz = Self.tableHalf.y + Self.lip
        let corners: [SIMD3<Float>] = [[-hx, 0, -hz], [hx, 0, -hz], [-hx, 0, hz], [hx, 0, hz]]
        let points = corners.compactMap { view.project($0) }
        guard points.count == 4 else { placeCamera(); return }
        let minX = points.map(\.x).min() ?? 0, maxX = points.map(\.x).max() ?? 0
        let minY = points.map(\.y).min() ?? 0, maxY = points.map(\.y).max() ?? 0
        let region = CGRect(origin: .zero, size: bounds).inset(by: frameInsets)
        guard region.width > 20, region.height > 20 else { placeCamera(); return }
        let scale = max((maxX - minX) / region.width, (maxY - minY) / region.height)
        let dy = (minY + maxY) / 2 - region.midY
        if abs(scale - 1) < 0.008, abs(dy) < 1.5 {
            fitBudget = 0
            overlay.ready = true
            publishOverlay(force: true)
            return
        }
        camDistance *= Float(min(1.5, max(0.67, scale)))
        let worldPerPoint = Float(hz * 2) / Float(max(1, maxY - minY))
        camTarget.z += Float(dy) * worldPerPoint * 0.7
        placeCamera()
    }

    private func placeCamera() {
        let from = camTarget + SIMD3(0, camDistance * cos(Self.tilt), camDistance * sin(Self.tilt))
        camera.look(at: camTarget, from: from, relativeTo: nil)
    }

    /// Screen positions of the slots, labels and cue — they only move with
    /// the camera, so this runs on fit and on demand, not every frame.
    private func publishOverlay(force: Bool = false) {
        guard let view = arView, overlay.ready || force else { return }
        var points: [Slot: CGPoint] = [:]
        for slot in [Slot.pa, .pd, .oa, .od, .oa2] {
            let p = Self.slotPosition(slot)
            let height = slot == .oa2 ? DiceCube.edge * Self.oa2Scale : DiceCube.edge
            if let s = view.project([p.x, height, p.z]) { points[slot] = s }
        }
        let pa = Self.slotPosition(.pa), od = Self.slotPosition(.od)
        let oa = Self.slotPosition(.oa), pd = Self.slotPosition(.pd)
        let h = Self.half
        var labels: [DiceTableLabel: CGPoint] = [:]
        func put(_ key: DiceTableLabel, _ w: SIMD3<Float>) { if let s = view.project(w) { labels[key] = s } }
        put(.yourStrike, [pa.x, 0, pa.z + h + 0.2])
        put(.yourGuard, [pd.x, 0, pd.z + h + 0.2])
        put(.chipMine, [pa.x, 0.02, 0])
        put(.chipTheirs, [oa.x, 0.02, 0])
        put(.theirFront, [od.x, 0, od.z + h])
        if let a = view.project([pa.x - h, DiceCube.edge, pa.z]), let b = view.project([pa.x + h, DiceCube.edge, pa.z]) {
            overlay.dieSize = abs(b.x - a.x)
        }
        let tray = Self.trayPosition(.pa)
        if let cue = view.project([0, DiceCube.edge + 0.1, tray.z - 0.55]) { overlay.cuePoint = cue }
        if let middle = view.project([0, 0, 0]) { overlay.centerPoint = middle }
        overlay.slotPoints = points
        overlay.labelPoints = labels
    }

    /// A die resting in its slot, in window coordinates.
    func dieFrame(_ slot: Slot) -> CGRect? {
        guard overlay.labelsVisible, let view = arView, view.window != nil,
              let point = overlay.slotPoints[slot] else { return nil }
        let centre = view.convert(point, to: nil)
        let edge = overlay.dieSize * (slot == .oa2 ? CGFloat(Self.oa2Scale) : 1)
        return CGRect(x: centre.x - edge / 2, y: centre.y - edge / 2, width: edge, height: edge)
    }

    /// Where a die is on the screen right now, window coordinates.
    func point(of slot: Slot) -> CGPoint? {
        guard let view = arView, view.window != nil, let die = dice[slot],
              let p = view.project(die.entity.position(relativeTo: nil)) else { return nil }
        return view.convert(p, to: nil)
    }

    // MARK: - Tweens

    private struct Tween {
        let start: Double
        let duration: Double
        let ease: (Float) -> Float
        let step: (Float) -> Void
        let done: (() -> Void)?
    }

    private func tween(_ seconds: Double, ease: @escaping (Float) -> Float = Ease.inOut, _ step: @escaping (Float) -> Void) async {
        guard arView != nil, updateSub != nil else { step(1); return }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            tweens.append(Tween(start: clock, duration: max(0.001, seconds), ease: ease, step: step, done: { cont.resume() }))
        }
    }

    private func wait(_ seconds: Double) async {
        guard seconds > 0 else { return }
        await tween(seconds, ease: Ease.linear) { _ in }
    }

    private func glide(_ die: DieEntity, to end: SIMD3<Float>, rotation: simd_quatf, duration: Double, arc: Float) async {
        let p0 = die.entity.position, q0 = die.entity.orientation
        await tween(duration) { k in
            die.entity.position = simd_mix(p0, end, SIMD3(repeating: k)) + [0, sin(Float.pi * k) * arc, 0]
            die.entity.orientation = simd_slerp(q0, rotation, k)
        }
        impactFeedback(1.6, kind: .felt)
    }

    private func runTweens() {
        guard !tweens.isEmpty else { return }
        var finished: [Tween] = []
        var keep: [Tween] = []
        for tw in tweens {
            let k = Float(max(0, min(1, (clock - tw.start) / tw.duration)))
            tw.step(tw.ease(k))
            if k >= 1 { finished.append(tw) } else { keep.append(tw) }
        }
        tweens = keep
        finished.forEach { $0.done?() }
    }

    private func clamp(_ face: Int) -> Int { max(0, min(5, face)) }
}

// MARK: - Pieces used again

/// Pieces of one mesh, thrown again and again: made ahead and put away instead of dropped. A put away
/// piece stays in the scene, switched off.
@MainActor
private final class PiecePool {
    private let root: Entity
    private let make: @MainActor () -> ModelEntity
    private var idle: [ModelEntity] = []
    private var made = 0

    init(_ root: Entity, make: @escaping @MainActor () -> ModelEntity) {
        self.root = root
        self.make = make
    }

    /// Makes some more ahead of time.
    func stock(_ count: Int, upTo most: Int) {
        for _ in 0..<max(0, min(count, most - made)) { put(new()) }
    }

    func take() -> ModelEntity {
        // The longest put away first: they lie in the scene in the order they were laid.
        let piece = idle.isEmpty ? new() : idle.removeFirst()
        piece.isEnabled = true
        return piece
    }

    func put(_ piece: ModelEntity) {
        piece.isEnabled = false
        idle.append(piece)
    }

    private func new() -> ModelEntity {
        made += 1
        let piece = make()
        root.addChild(piece)
        return piece
    }
}

// MARK: - Easing

enum Ease {
    static let linear: (Float) -> Float = { $0 }
    static let inQuad: (Float) -> Float = { $0 * $0 }
    static let out: (Float) -> Float = { 1 - pow(1 - $0, 3) }
    static let inOut: (Float) -> Float = { k in k < 0.5 ? 4 * k * k * k : 1 - pow(-2 * k + 2, 3) / 2 }
}

// MARK: - Hold (dice in the player's hand)

private struct Hold {
    var point: SIMD3<Float>
    var samples: [(Double, SIMD3<Float>)]
    var axes: [SIMD3<Float>]
    var previous: SIMD3<Float>
    var shake: Float = 0
    var rattleIn: Double = 0
}

// MARK: - Playback of a baked clip

@MainActor
private final class Playback {
    let clip: DiceThrowClip
    let dice: [DieEntity]
    let slot: DiceBattleViewModel.Slot?
    /// Geometry face each die must show; nil until the server answers (hops).
    private(set) var targets: [Int?]
    var time: Float = 0
    var impactCursor = 0
    var onDone: (() -> Void)?
    private(set) var isFinished = false
    /// Hand / slot position minus the clip's first frame, blended out over 0.2 s.
    let startOffset: [SIMD3<Float>]
    private var cFrom: [simd_quatf]
    private var cTo: [simd_quatf?]
    private var cT0: [Float]
    private var cT1: [Float]

    init(clip: DiceThrowClip, dice: [DieEntity], targets: [Int?], slot: DiceBattleViewModel.Slot? = nil) {
        self.clip = clip
        self.dice = dice
        self.slot = slot
        self.targets = targets
        var offsets: [SIMD3<Float>] = []
        var c0: [simd_quatf] = []
        for (k, die) in dice.enumerated() {
            let start = clip.pose(die: k, at: 0)
            offsets.append(die.entity.position - start.position)
            // Keeps the die exactly as it looks right now at t = 0.
            c0.append((start.rotation.inverse * die.entity.orientation).normalized)
        }
        startOffset = offsets
        cFrom = c0
        cTo = Array(repeating: nil, count: dice.count)
        cT0 = Array(repeating: 0, count: dice.count)
        cT1 = Array(repeating: 0, count: dice.count)
        for (k, target) in targets.enumerated() {
            if let target { setTarget(k, geo: target) }
        }
    }

    /// Fix the face die `k` lands on; the turn happens in the air before its first impact.
    func setTarget(_ k: Int, geo: Int) {
        guard k < dice.count else { return }
        let launch = clip.launch[k], first = clip.firstImpact[k]
        cFrom[k] = correction(k)
        cTo[k] = DiceCube.correction(final: clip.finalRotation(die: k), targetGeo: geo)
        cT0[k] = max(time, launch)
        let window = max(0.1, min(0.45, (first - launch) * 0.85))
        cT1[k] = max(cT0[k] + 0.12, min(launch + window, first - 0.02))
        targets[k] = geo
    }

    /// Latest time die `k` may reach while its face is still unknown.
    func holdTime(_ k: Int) -> Float {
        max(clip.launch[k] + 0.05, clip.firstImpact[k] - 0.12)
    }

    func correction(_ k: Int) -> simd_quatf {
        guard let to = cTo[k] else { return cFrom[k] }
        let span = max(0.001, cT1[k] - cT0[k])
        return simd_slerp(cFrom[k], to, DiceCube.smoothstep((time - cT0[k]) / span))
    }

    func finish() {
        guard !isFinished else { return }
        isFinished = true
        let done = onDone
        onDone = nil
        done?()
    }
}

// MARK: - One die (body + six face plates)

@MainActor
private final class DieEntity {
    let kind: DiceKind
    let entity = Entity()
    private let body: ModelEntity
    private var plates: [ModelEntity] = []
    private var textures: [TextureResource?] = Array(repeating: nil, count: 6)
    /// The runes' light on each face, and whose it is.
    private var lights: [TextureResource?] = Array(repeating: nil, count: 6)
    private var signs: [DiceRuneSign?] = Array(repeating: nil, count: 6)
    private var breaths: [Float] = Array(repeating: 0, count: 6)
    /// The colour the pool under this die wears now.
    var poolPower: DiceRunePower?
    private var glowing: Int?
    /// Each face's material as it is at rest. Roughness and metal are dear to set (RealityKit goes over the
    /// whole shader each time, a millisecond and more), and a face that breathes is set anew twenty times a second.
    private var materials: [PhysicallyBasedMaterial?] = Array(repeating: nil, count: 6)
    /// What each plate wears now, so an unchanged face isn't painted again.
    private var painted = Array(repeating: false, count: 6)
    private var glows: [Float] = Array(repeating: 0, count: 6)
    private var look: DiceLook = .default

    init(kind: DiceKind) {
        self.kind = kind
        // The face art runs to the edge of the flat face (Art, 2026-12-21: the
        // picture sat in a wide margin and read small). A tighter bevel (0.03)
        // leaves a flat face of 92.5% of the edge; the plate takes 92%.
        body = ModelEntity(mesh: .generateBox(size: DiceCube.edge, cornerRadius: 0.03), materials: [])
        entity.addChild(body)
        let plateMesh = MeshResource.generatePlane(width: DiceCube.edge * 0.92, height: DiceCube.edge * 0.92)
        for geo in 0..<6 {
            let plate = ModelEntity(mesh: plateMesh, materials: [])
            plate.orientation = DiceCube.decalRotation(geo: geo)
            plate.position = DiceCube.normals[geo] * (DiceCube.half + 0.003)
            entity.addChild(plate)
            plates.append(plate)
        }
        applyBody()
    }

    /// The die body follows the skin: bronze, bone, obsidian, gold, ice, void stone.
    private func applyBody() {
        var bodyMaterial = PhysicallyBasedMaterial()
        bodyMaterial.baseColor = .init(tint: look.skin.bodyColor(kind))
        bodyMaterial.metallic = .init(floatLiteral: look.skin.bodyMetallic)
        bodyMaterial.roughness = .init(floatLiteral: look.skin.bodyRoughness)
        body.model?.materials = [bodyMaterial]
    }

    /// `rune(serverFace)` → rune asset on that face, nil for a bare face.
    func setFaces(look newLook: DiceLook, _ rune: (Int) -> String?) {
        if newLook != look {
            look = newLook
            materials = Array(repeating: nil, count: 6)
            applyBody()
        }
        for geo in 0..<6 {
            let serverFace = DiceCube.serverFace[geo]
            let art = DiceFaceArt.Face(kind: kind, serverFace: serverFace, runeAsset: rune(serverFace), look: look)
            let texture = DiceFaceArt.texture(art)
            // Asked for before every throw, mostly with nothing changed.
            guard !painted[geo] || glows[geo] != 0 || texture !== textures[geo] else { continue }
            textures[geo] = texture
            lights[geo] = DiceFaceArt.light(art)
            signs[geo] = art.sign
            materials[geo] = nil
            applyMaterial(geo, glow: 0)
        }
    }

    func glow(face: Int?, amount: Float) {
        if let old = glowing, old != face { applyMaterial(old, glow: 0) }
        glowing = amount > 0.01 ? face : nil
        if let face { applyMaterial(face, glow: amount) }
    }

    func sign(on geo: Int) -> DiceRuneSign? { signs[geo] }

    /// How far the flash of a fired rune has the face now, 0 at rest.
    func extra(_ geo: Int) -> Float { glows[geo] }

    /// A rune's light rises and falls, −1…1.
    func breathe(_ geo: Int, _ amount: Float) {
        breaths[geo] = amount
        applyMaterial(geo, glow: glows[geo])
    }

    /// A face without its picture: thirty of them are made for every match.
    private static let bare: PhysicallyBasedMaterial = {
        var m = PhysicallyBasedMaterial()
        m.roughness = .init(floatLiteral: 0.5)
        m.metallic = .init(floatLiteral: 0.2)
        return m
    }()

    private func atRest(_ geo: Int) -> PhysicallyBasedMaterial {
        if let made = materials[geo] { return made }
        var m = Self.bare
        if let tex = textures[geo] {
            m.baseColor = .init(tint: .white, texture: .init(tex))
            // Always lit, so it is seen in the air and in the hand too.
            // No colour beside the texture: RealityKit adds the two, white burnt the face out.
            if let light = lights[geo] { m.emissiveColor = .init(texture: .init(light)) }
        } else {
            m.baseColor = .init(tint: look.skin.bodyColor(kind))
        }
        materials[geo] = m
        return m
    }

    private func applyMaterial(_ geo: Int, glow: Float) {
        var m = atRest(geo)
        if lights[geo] != nil {
            m.emissiveIntensity = 1.1 + 0.3 * breaths[geo] + 2 * glow
        } else if glow > 0.01, let tex = textures[geo] {
            m.emissiveColor = .init(texture: .init(tex))
            m.emissiveIntensity = glow
        }
        plates[geo].model?.materials = [m]
        painted[geo] = true
        glows[geo] = glow
    }
}
