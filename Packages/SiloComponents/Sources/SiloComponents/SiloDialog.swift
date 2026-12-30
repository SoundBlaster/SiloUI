import Foundation
import SiloCore

/// Centered message and action row. The host wraps detail lines and measures
/// button labels with its actual font. Neither rendering nor layout runs a timer.
public struct SiloDialog: SiloComponent {
    public struct Action: Sendable {
        let id: String
        let title: String
        let width: CGFloat

        public init(_ title: String, id: String, titleWidth: CGFloat) {
            self.id = id
            self.title = title
            self.width = 24 + (titleWidth.isFinite ? max(0, titleWidth) : 0)
        }
    }

    private let title: String
    private let lines: [String]
    private let actions: [Action]
    private let focus: String?
    private let activity: Bool

    public init(_ title: String, detailLines: [String] = [], actions: [Action] = [],
                focusedID: String? = nil, activity: Bool = false) {
        self.title = title
        self.lines = detailLines
        self.actions = actions
        self.focus = focusedID
        self.activity = activity
    }

    public func render(in layout: inout SiloLayout) {
        let area = layout.bounds
        guard !area.isEmpty else { return }
        let textHeight: CGFloat = lines.isEmpty ? 23 : 35 + CGFloat(lines.count * 21)
        let top = min(area.maxY - textHeight - (actions.isEmpty ? 0 : 53),
                      (area.midY - (textHeight + (actions.isEmpty ? 0 : 29)) / 2).rounded())
        if activity {
            SiloActivityIndicator(in: CGRect(x: area.midX - 8, y: top - 29, width: 16, height: 16))
                .render(in: &layout)
        }
        SiloText(title, in: CGRect(x: 0, y: top, width: area.width, height: 23),
                 size: 19, alignment: .center).render(in: &layout)
        for (index, line) in lines.enumerated() {
            let rect = CGRect(x: 0, y: top + 35 + CGFloat(index * 21), width: area.width, height: 21)
            SiloText(line, in: rect, size: 14, ink: .cyan, alignment: .center, font: .terminal)
                .render(in: &layout)
        }
        let width = actions.reduce(CGFloat.zero) { $0 + $1.width } + CGFloat(max(0, actions.count - 1) * 16)
        var x = (area.midX - width / 2).rounded()
        for action in actions {
            let rect = CGRect(x: x, y: top + textHeight + 28, width: action.width, height: 26)
            SiloButton(action.title, id: action.id, in: rect, style: .plain,
                       ink: focus == action.id ? .amber : .highlight, size: 13,
                       alignment: .leading, titleInset: 12).render(in: &layout)
            x += action.width + 16
        }
    }
}
