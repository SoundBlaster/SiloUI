import CoreGraphics
import Testing
@testable import SiloCanvas

@MainActor
@Test func fitsWithoutDistortion() throws {
    let scene = CGSize(width: 320, height: 160)
    let fit = try #require(SiloSurface.fit(scene, in: CGSize(width: 640, height: 480)))
    #expect(CGRect(origin: .zero, size: scene).applying(fit) == CGRect(x: 0, y: 80, width: 640, height: 320))
    #expect(SiloSurface.fit(.zero, in: scene) == nil)
    #expect(SiloSurface.fit(scene, in: .zero) == nil)
}
