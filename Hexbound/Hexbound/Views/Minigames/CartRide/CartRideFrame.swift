import CoreGraphics
import Foundation
import simd

// MARK: - What a frame is made of

/// Mirrors `CartFrame` in CartRide.metal.
struct CartFrameUniforms {
    var viewProjection: simd_float4x4
    var tint: SIMD4<Float>
    var fog: SIMD4<Float>
    var bend: SIMD2<Float>
    var scroll: Float
    var lamp: Float
    var vein: Float
    var pad0: Float = 0
    var pad1: Float = 0
    var pad2: Float = 0
}

/// A picture standing in the tunnel. Mirrors `CartBoard`.
struct CartBoard {
    var origin: SIMD4<Float>
    var axisX: SIMD4<Float>
    var axisY: SIMD4<Float>
    var color: SIMD4<Float>
    var source: SIMD4<Float>

    /// - Parameters:
    ///   - turn: radians, counter-clockwise.
    ///   - hot: how much of its own light it has, 0…1.
    ///   - cut: nothing is drawn above this share of its height.
    init(_ sprite: CartSprite, at place: SIMD3<Float>, width: Float, height: Float, turn: Float = 0,
         hot: Float = 0, alpha: Float = 1, cut: Float = 2, color: SIMD3<Float> = SIMD3(1, 1, 1)) {
        let s = sin(turn), c = cos(turn)
        origin = SIMD4(place, cut)
        axisX = SIMD4(c * width, s * width, 0, hot)
        axisY = SIMD4(-s * height, c * height, 0, alpha)
        self.color = SIMD4(color, 1)
        source = sprite.source
    }
}

/// A particle on the screen. Mirrors `CartSpark`.
struct CartSpark {
    var center: SIMD2<Float>
    var reach: SIMD2<Float>
    var color: SIMD4<Float>
    var source: SIMD4<Float>
    var angle: Float
    var kind: Float
    var view: SIMD2<Float>

    static let dot: Float = 0, picture: Float = 1, solid: Float = 2
}

struct CartFrameState {
    var uniforms: CartFrameUniforms
    var boards: [CartBoard]
    var sparks: [CartSpark]
}

// MARK: - Camera

/// Where the player looks from, and where a point of the tunnel lands on the
/// screen (the taps need it).
struct CartCamera {
    let viewProjection: simd_float4x4
    let bend: SIMD2<Float>
    let view: SIMD2<Float>
    private let pointsPerUnit: Float

    init(eye: SIMD3<Float>, target: SIMD3<Float>, roll: Float, bend: SIMD2<Float>, view: CGSize) {
        self.bend = bend
        self.view = SIMD2(Float(view.width), Float(view.height))
        let aspect = self.view.x / self.view.y
        let halfAngle: Float = (aspect < 0.62 ? 70 : 58) * .pi / 360
        let zoom = 1 / tan(halfAngle)
        pointsPerUnit = self.view.y / 2 * zoom

        let back = simd_normalize(eye - target)
        let right = simd_normalize(simd_cross(SIMD3(0, 1, 0), back))
        let up = simd_cross(back, right)
        let c = cos(roll), s = sin(roll)
        let x = right * c + up * s
        let y = up * c - right * s
        let looking = simd_float4x4(columns: (
            SIMD4(x.x, y.x, back.x, 0),
            SIMD4(x.y, y.y, back.y, 0),
            SIMD4(x.z, y.z, back.z, 0),
            SIMD4(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(back, eye), 1)
        ))
        let near: Float = 0.1, far: Float = 90
        let depth = far / (near - far)
        let projection = simd_float4x4(columns: (
            SIMD4(zoom / aspect, 0, 0, 0),
            SIMD4(0, zoom, 0, 0),
            SIMD4(0, 0, depth, -1),
            SIMD4(0, 0, near * depth, 0)
        ))
        viewProjection = projection * looking
    }

    struct Spot {
        let point: SIMD2<Float>
        let distance: Float
        /// Screen points in one unit at that distance.
        let scale: Float
    }

    func spot(of place: SIMD3<Float>) -> Spot {
        let d = max(0, -place.z)
        let bent = SIMD4(place.x + bend.x * d * d, place.y + bend.y * d * d, place.z, 1)
        let clip = viewProjection * bent
        let w = max(0.05, clip.w)
        let point = SIMD2((clip.x / w + 1) / 2 * view.x, (1 - clip.y / w) / 2 * view.y)
        return Spot(point: point, distance: w, scale: pointsPerUnit / w)
    }
}
