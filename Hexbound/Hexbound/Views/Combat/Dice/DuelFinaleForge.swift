//
//  DuelFinaleForge.swift
//  Hexbound
//
//  The end of a fight, made ready before it comes. A card has to be drawn into a picture, a second
//  3D view made and the card cut into some ninety solid pieces: the frame the finale began with
//  did all of it at once, and the fight stood still for the length of it. Now both cards are drawn
//  and the view is made while the curtain is shut, and the pieces are cut, a few a frame, when the
//  server names the loser, some seconds before his card breaks. An end nobody saw coming (a flight
//  from the fight) is made on the spot, while the card is on its way.
//

import SwiftUI

/// The card that breaks: the loser's hero card, or the boss in his pit.
struct DuelFinaleCard: View {
    let loser: FighterProfile
    let side: DuelSide
    var boss: BossInfo?
    var dungeonId: String?

    static func size(on screen: CGSize) -> CGSize {
        let width = min(screen.width * 0.58, 260)
        return CGSize(width: width, height: width * DuelStageCard.aspect)
    }

    var body: some View {
        if let boss {
            BossFinaleCard(boss: boss, dungeonId: dungeonId)
        } else {
            DuelStageCard(profile: loser, mirrored: side == .enemy)
        }
    }
}

@MainActor
final class DuelFinaleForge {
    /// Who is on a card that was drawn, and by which picture of him: one that came later has it drawn again.
    private struct Likeness: Equatable {
        let loser: FighterProfile
        let isBoss: Bool
        let portrait: ObjectIdentifier?
        let size: CGSize
    }

    /// Whatever the end needs whoever falls is made: the curtain may part.
    var isReady = false
    private var drawn: [DuelSide: (of: Likeness, image: UIImage)] = [:]
    private var scene: CardShatterScene?
    private var broken: (of: Likeness, pieces: Task<CardShatterScene?, Never>)?

    /// The view the pieces fly in.
    func prepareScene(on screen: CGSize) {
        if scene == nil, broken == nil { scene = CardShatterScene(size: screen) }
    }

    /// The card as a picture: it flies as one, and its pieces are cut out of it.
    @discardableResult
    func image(of card: DuelFinaleCard, on screen: CGSize, cache: GameDataCache) -> UIImage? {
        let who = likeness(of: card, on: screen, cache: cache)
        if let known = drawn[card.side], known.of == who { return known.image }
        let size = DuelFinaleCard.size(on: screen)
        let renderer = ImageRenderer(content: card.frame(width: size.width, height: size.height).environment(cache))
        renderer.scale = 3
        guard let image = renderer.cgImage.map({ UIImage(cgImage: $0, scale: 3, orientation: .up) }) else { return nil }
        drawn[card.side] = (who, image)
        return image
    }

    /// The card in pieces, ready to break at `at`; nil = there is nothing to cut.
    @discardableResult
    func pieces(of card: DuelFinaleCard, at center: CGPoint, on screen: CGSize, element: DuelElement,
                cache: GameDataCache) -> Task<CardShatterScene?, Never>? {
        let who = likeness(of: card, on: screen, cache: cache)
        if let broken, broken.of == who { return broken.pieces }
        guard let picture = image(of: card, on: screen, cache: cache)?.cgImage else { return nil }
        let place = scene ?? CardShatterScene(size: screen)
        scene = nil
        let setup = ShatterSetup(image: picture, cardSize: DuelFinaleCard.size(on: screen), center: center, viewSize: screen,
                                 seed: card.loser.id, element: element)
        let pieces: Task<CardShatterScene?, Never> = Task { await place.build(setup) ? place : nil }
        broken = (who, pieces)
        return pieces
    }

    private func likeness(of card: DuelFinaleCard, on screen: CGSize, cache: GameDataCache) -> Likeness {
        let portrait: UIImage?
        if let boss = card.boss {
            portrait = EnemyPortraitResolver.fullBodyAsset(boss).flatMap { UIImage(named: $0) }
        } else {
            portrait = AvatarImageView.bundled(card.loser.avatar, seed: card.loser.id, cache: cache)
        }
        return Likeness(loser: card.loser, isBoss: card.boss != nil, portrait: portrait.map { ObjectIdentifier($0) }, size: screen)
    }
}
