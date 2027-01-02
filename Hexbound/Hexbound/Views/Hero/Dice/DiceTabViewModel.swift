//
//  DiceTabViewModel.swift
//  Hexbound
//
//  Hero → Dice tab: both dice, their sockets and the class's nine runes.
//  GET /api/dice, POST /api/dice/socket (DICE_RUNES_DESIGN.md §5).
//

import Foundation
import SwiftUI

@MainActor
@Observable
final class DiceTabViewModel {
    var data: DiceLoadoutResponse?
    var isLoading = false
    var errorMessage: String?
    /// Face the player tapped — drives the rune picker sheet.
    var picking: (kind: DiceKind, face: Int)?
    var savingFace: (kind: DiceKind, face: Int)?
    /// The stone on its way down to a face; the face shows it when it has landed.
    private(set) var falling: Drop?
    /// The last stone that landed: its face flashes once for every new one.
    private(set) var landed: Drop?
    /// What the server is being asked for, shown before it answers.
    private(set) var pending: Drop?

    /// A rune coming down on a face. `id` tells two drops on one face apart.
    struct Drop: Equatable {
        let id = UUID()
        let kind: DiceKind
        let face: Int
        let rune: DiceRuneEntry

        func isOn(_ kind: DiceKind, _ face: Int) -> Bool { self.kind == kind && self.face == face }
    }

    static let fallSeconds: Double = 0.26

    private let appState: AppState
    let characterId: String

    init(appState: AppState, characterId: String) {
        self.appState = appState
        self.characterId = characterId
    }

    func load() async {
        if data == nil { isLoading = true }
        defer { isLoading = false }
        do {
            data = try await APIClient.shared.get(APIEndpoints.dice, params: ["character_id": characterId])
            errorMessage = nil
        } catch {
            errorMessage = (error as? APIError)?.errorDescription ?? tr("Couldn't load your dice", "Кости не загрузились")
        }
    }

    // MARK: - Derived

    func runes(for kind: DiceKind) -> [DiceRuneEntry] {
        (data?.runes ?? []).filter { $0.die == kind.profileKey }
    }

    func runeKey(_ kind: DiceKind, face: Int) -> String? {
        guard let die = data?.loadout(kind), die.runes.indices.contains(face) else { return nil }
        if let pending, pending.kind == kind {
            if pending.face == face { return pending.rune.key }
            // Moved: it has left its old face already.
            if die.runes[face] == pending.rune.key { return nil }
        }
        return die.runes[face]
    }

    /// The picker's order: what can be set now, what stands on another face, then what is
    /// still to be learnt. The one rune a hero owned lay under the fold, below the locked
    /// (QA 2026-12-29).
    func shelf(for kind: DiceKind) -> [DiceRuneEntry] {
        let all = runes(for: kind)
        return all.filter { $0.owned && $0.socketed == nil }
            + all.filter { $0.owned && $0.socketed != nil }
            + all.filter { !$0.owned }
    }

    /// Owned runes for this die that aren't socketed anywhere yet.
    func idleRunes(_ kind: DiceKind) -> Int {
        runes(for: kind).filter { $0.owned && $0.socketed == nil }.count
    }

    var hasFreeSocketAndRune: Bool {
        guard let d = data else { return false }
        return (d.dice.atk.used < d.dice.atk.sockets && idleRunes(.attack) > 0)
            || (d.dice.grd.used < d.dice.grd.sockets && idleRunes(.guardDie) > 0)
    }

    /// Whether the server will take it: a free socket, a swap or a move, and one Great rune a die.
    private func fits(_ rune: DiceRuneEntry, kind: DiceKind, face: Int, in data: DiceLoadoutResponse) -> Bool {
        let die = data.loadout(kind)
        guard die.runes.indices.contains(face) else { return false }
        let others = die.runes.enumerated().compactMap { index, key in
            index == face || key == rune.key ? nil : key
        }
        guard others.count < die.sockets else { return false }
        return rune.tier != "great" || !others.contains { data.rune($0)?.tier == "great" }
    }

    /// The stone falls on the face and strikes it: seen at once that it is set.
    func drop(_ rune: DiceRuneEntry, kind: DiceKind, face: Int) {
        let stone = Drop(kind: kind, face: face, rune: rune)
        falling = stone
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.fallSeconds))
            guard let self, self.falling == stone else { return }
            self.falling = nil
            self.landed = stone
            HapticManager.medium()
            SFXManager.shared.play(.uiEquip)
            // Forgotten once seen: a face drawn again must not flash again.
            try? await Task.sleep(for: .seconds(1))
            if self.landed == stone { self.landed = nil }
        }
    }

    // MARK: - Actions

    func tapFace(_ kind: DiceKind, face: Int) {
        guard data != nil else { return }
        HapticManager.selection()
        picking = (kind, face)
    }

    func socket(_ rune: DiceRuneEntry?, kind: DiceKind, face: Int) {
        picking = nil
        guard let current = data else { return }
        if current.inMatch {
            appState.showToast(tr("Finish your fight first", "Сначала закончи бой"), subtitle: tr("Runes can't change mid-match", "В бою руны не меняют"), type: .info)
            return
        }
        savingFace = (kind, face)
        let early: Drop? = rune.flatMap {
            fits($0, kind: kind, face: face, in: current) ? Drop(kind: kind, face: face, rune: $0) : nil
        }
        pending = early
        if rune != nil { GuideManager.shared.runeSet(kind, face: face) }
        if let early { drop(early.rune, kind: kind, face: face) }
        Task { [weak self] in
            guard let self else { return }
            defer {
                self.savingFace = nil
                if self.pending == early { self.pending = nil }
            }
            do {
                let updated: DiceLoadoutResponse = try await APIClient.shared.post(
                    APIEndpoints.diceSocket,
                    body: DiceSocketRequest(characterId: self.characterId, die: kind.profileKey,
                                            faceIndex: face, runeKey: rune?.key)
                )
                self.data = updated
                if let rune {
                    if early == nil { self.drop(rune, kind: kind, face: face) }
                    self.appState.showToast(tr("\(rune.name) socketed", "\(rune.name.tr): руна поставлена"), subtitle: "\(kind.title) · \(DiceZone.of(face: face).label)", type: .success)
                } else {
                    HapticManager.success()
                    SFXManager.shared.play(.uiUnequip)
                }
            } catch {
                self.falling = nil
                if rune != nil { GuideManager.shared.runeRefused() }
                HapticManager.error()
                let msg = (error as? APIError)?.errorDescription ?? tr("Couldn't change the rune", "Руну сменить не удалось")
                self.appState.showToast(tr("Rune not socketed", "Руна не поставлена"), subtitle: msg, type: .error,
                                        actionLabel: tr("Retry", "Ещё раз"), action: { [weak self] in self?.socket(rune, kind: kind, face: face) })
            }
        }
    }
}
