//
//  PictureSheet.swift
//  Hexbound
//
//  Many small pictures on one. A `Canvas` keeps only so many pictures on the GPU: the forty-eight
//  townsfolk beside the duel table, each a picture of his own, did not fit, and were loaded anew
//  frame after frame, on the main thread. (Found by the battle bench, 2026-12-31: a third of all
//  the main thread did in a fight.) On a sheet they are one picture, loaded once.
//

import SwiftUI
import UIKit

struct PictureSheet: @unchecked Sendable {
    /// Clear room round each picture: no neighbour shows at its edge.
    private static let edge: CGFloat = 1

    let image: Image
    /// The sheet's size in points, and that of one picture without its room.
    let size: CGSize, cell: CGSize
    private let columns: Int, rows: Int

    /// `paint` gets the picture's number and its place. Not on the main thread.
    init?(count: Int, cell: CGSize, scale: CGFloat, paint: (Int, CGRect, CGContext) -> Void) {
        guard count > 0 else { return nil }
        let columns = 8, rows = (count + columns - 1) / columns
        let step = CGSize(width: cell.width + 2 * Self.edge, height: cell.height + 2 * Self.edge)
        let size = CGSize(width: step.width * CGFloat(columns), height: step.height * CGFloat(rows))
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        format.preferredRange = .standard
        let sheet = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            for index in 0..<count {
                let place = CGRect(x: CGFloat(index % columns) * step.width + Self.edge,
                                   y: CGFloat(index / columns) * step.height + Self.edge, width: cell.width, height: cell.height)
                ctx.cgContext.saveGState()
                ctx.cgContext.clip(to: place)
                paint(index, place, ctx.cgContext)
                ctx.cgContext.restoreGState()
            }
        }
        // Where the GPU can take it from without a copy.
        image = Image(uiImage: sheet.preparingForDisplay() ?? sheet)
        (self.size, self.cell, self.columns, self.rows) = (size, cell, columns, rows)
    }

    fileprivate func part(_ index: Int) -> CGRect {
        CGRect(x: CGFloat(index % columns) / CGFloat(columns), y: CGFloat(index / columns) / CGFloat(rows),
               width: 1 / CGFloat(columns), height: 1 / CGFloat(rows))
    }

    /// The picture's place with its room round it.
    fileprivate func roomy(_ rect: CGRect) -> CGRect {
        rect.insetBy(dx: -Self.edge * rect.width / cell.width, dy: -Self.edge * rect.height / cell.height)
    }
}

extension GraphicsContext {
    /// One picture of a sheet.
    func draw(_ index: Int, of sheet: PictureSheet, in rect: CGRect) {
        draw(sheet.part(index), of: sheet.image, size: sheet.size, in: sheet.roomy(rect))
    }

    /// A part of a picture, in shares of it, stretched to `rect`.
    func draw(_ part: CGRect, of image: Image, size: CGSize, in rect: CGRect) {
        let piece = CGSize(width: size.width * part.width, height: size.height * part.height)
        guard piece.width > 0, piece.height > 0 else { return }
        var ctx = self
        ctx.translateBy(x: rect.minX, y: rect.minY)
        ctx.scaleBy(x: rect.width / piece.width, y: rect.height / piece.height)
        ctx.fill(Path(CGRect(origin: .zero, size: piece)), with: .tiledImage(image, sourceRect: part))
    }
}
