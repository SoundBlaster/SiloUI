import Foundation
import SiloCore

/// Six masked slots and twelve targets. The host owns the digits and verification.
/// Target IDs are key.0 through key.9, clearCode and erase.
public struct SiloPINPanel: SiloComponent {
    /// The single active slot outline. Hosts can animate it without guessing its geometry.
    public static let focusTraceID = "focus"

    private let filled: Int
    private let prompt: String
    private let rejected: Bool
    private let isEnabled: Bool
    private let clearTitle: String
    private let deleteTitle: String
    private let deleteLabel: String

    public init(filled: Int, prompt: String, rejected: Bool = false, isEnabled: Bool = true,
                clearTitle: String = "CLEAR", deleteTitle: String = "‹  DEL",
                deleteLabel: String = "Delete digit") {
        self.filled = min(6, max(0, filled))
        self.prompt = prompt
        self.rejected = rejected
        self.isEnabled = isEnabled
        self.clearTitle = clearTitle
        self.deleteTitle = deleteTitle
        self.deleteLabel = deleteLabel
    }

    public var preferredSize: CGSize { content.preferredSize }
    public func render(in layout: inout SiloLayout) { content.render(in: &layout) }

    private var content: some SiloComponent {
        SiloVStack {
            SiloHStack(spacing: 5) {
                for index in 0..<6 {
                    slot(index)
                }
            }.frame(height: 49).padding(horizontal: 29, vertical: 19)
            SiloText(prompt,
                     size: 13, ink: rejected ? .amber : .cyan, alignment: .center, font: .terminal)
                .frame(height: 26)
            keys.padding(horizontal: 31)
        }
    }

    private func slot(_ index: Int) -> some SiloComponent {
        SiloPanel(border: nil) {
            SiloShape(ink: .cyan, intensity: 0.65, traceID: "slot.\(index)") {
                .outline($0.insetBy(dx: 0.45, dy: 0.45), width: 0.9)
            }
            if index == filled && isEnabled {
                SiloShape(ink: .amber, intensity: 0.73, traceID: Self.focusTraceID) {
                    .outline($0.insetBy(dx: 2.5, dy: 2.5), width: 1.8)
                }
            } else if index < filled {
                for axis in 0..<4 {
                    let angle = CGFloat(axis) * .pi / 4
                    let dx = cos(angle) * 8
                    let dy = sin(angle) * 8
                    SiloShape(ink: .highlight) { rect in
                        .path([CGPoint(x: rect.midX - dx, y: rect.midY - dy),
                               CGPoint(x: rect.midX + dx, y: rect.midY + dy)], width: 1.8)
                    }
                }
            }
        }
    }

    private var keys: some SiloComponent {
        SiloVStack(spacing: 8) {
            for row in 0..<3 {
                SiloHStack(spacing: 8) {
                    for column in 1...3 {
                        let digit = row * 3 + column
                        SiloButton(String(digit), id: "key.\(digit)", size: 23, isEnabled: isEnabled).frame(height: 46)
                    }
                }
            }
            SiloHStack(spacing: 8) {
                SiloButton(clearTitle, id: "clearCode", ink: .cyan, isEnabled: isEnabled).frame(height: 46)
                SiloButton("0", id: "key.0", size: 23, isEnabled: isEnabled).frame(height: 46)
                SiloButton(deleteTitle, id: "erase", label: deleteLabel, ink: .cyan, isEnabled: isEnabled).frame(height: 46)
            }
        }
    }
}
