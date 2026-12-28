#if os(macOS)
import AppKit
import SwiftUI
import ZeroKitMac

/// A window-sized ZeroKit surface. The controller owns scene construction and input.
/// SwiftUI keeps the controller alive across updates (ZeroKit's delegate is weak).
@MainActor
public struct SiloInteractiveSurface<Page: ZeroKitPageController>: NSViewRepresentable {
    private let makePage: () -> Page
    private let update: (Page, ZeroKitCanvasView) -> Void

    public init(makePage: @escaping () -> Page,
                update: @escaping (Page, ZeroKitCanvasView) -> Void) {
        self.makePage = makePage
        self.update = update
    }

    public func makeCoordinator() -> Page { makePage() }

    public func makeNSView(context: Context) -> NSView {
        do {
            let canvas = try ZeroKitCanvasView(frame: .zero)
            canvas.followSystemAppearance = false
            canvas.isLightMode = false
            canvas.controller = context.coordinator
            Task { @MainActor [weak canvas] in
                guard let canvas, let window = canvas.window, canvas.controller != nil else { return }
                window.makeFirstResponder(canvas)
            }
            return canvas
        } catch {
            return NSTextField(wrappingLabelWithString: "Metal unavailable: \(error.localizedDescription)")
        }
    }

    public func updateNSView(_ view: NSView, context: Context) {
        guard let canvas = view as? ZeroKitCanvasView else { return }
        update(context.coordinator, canvas)
        canvas.requestRender()
    }

    public static func dismantleNSView(_ view: NSView, coordinator: Page) {
        (view as? ZeroKitCanvasView)?.controller = nil
    }
}
#endif
