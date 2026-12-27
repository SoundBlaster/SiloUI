import CitizenRecordFeature
import Foundation
import JudicialFeature
import SiloComponents
import SiloCore

struct JudicialScene {
    static let rowHeight: CGFloat = 43
    static let splitWidth: CGFloat = 768
    static let inspectorWidth: CGFloat = 400

    static let baseHeight: CGFloat = 604

    struct Viewport: Equatable {
        let width: CGFloat
        let height: CGFloat
        let scale: CGFloat

        init(window: CGSize, compactHeight: Bool) {
            let available = max(window.width - 30, 1)
            let space = max(1, window.height - 16)
            if !compactHeight && available >= splitWidth {
                // Grow the type and the controls together. Keep the whole page visible
                // in landscape and use the remaining vertical space for more records.
                scale = max(1, min(available / 1008, space / baseHeight))
                width = available / scale
                height = max(baseHeight, space / scale)
            } else {
                let fitted = compactHeight ? min(600, available) : available
                width = max(RecordLayout.size.width, min(600, fitted))
                scale = fitted / width
                height = available >= 600 && !compactHeight ? max(baseHeight, space / scale) : baseHeight
            }
        }
    }

    let directory: Directory
    let log: RecordScroll
    let focus: String?
    let portrait: SceneImage?
    let width: CGFloat
    var height: CGFloat = Self.baseHeight

    var layout: SiloLayout {
        SiloLayout(size: CGSize(width: width, height: height)) {
            SiloShape(ink: .background) { .fill($0) }
            SiloVStack {
                header.padding(horizontal: 4)
                if width >= Self.splitWidth {
                    SiloHStack {
                        if directory.page == .results {
                            results
                        } else {
                            RegistryBackdrop(content: results)
                        }
                        SiloShape(intensity: 0.42) { .fill($0) }.frame(width: 1).padding(vertical: 8)
                        currentPage.frame(width: Self.inspectorWidth)
                    }
                } else {
                    currentPage
                }
                SiloShape(intensity: 0.77) { .fill($0) }.frame(height: 3).padding(horizontal: 4)
            }.padding(vertical: 3)
        }
    }

    private var currentPage: some SiloComponent {
        SiloPanel(border: nil) {
            switch directory.page {
            case .results:
                if width >= Self.splitWidth { levelIndex }
                else { results }
            case let .keypad(person): keypad(person)
            case let .detail(person): detail(person)
            }
        }
    }

    private var selectedNumber: String? {
        switch directory.page {
        case .results: nil
        case let .keypad(person), let .detail(person): person.number
        }
    }

    private var header: some SiloComponent {
        SiloVStack {
            SiloShape(intensity: 0.92) { .fill($0) }.frame(height: 3)
            SiloHStack {
                scales.frame(width: 48, height: 51)
                SiloText("JUDICIAL", size: 26, ink: .phosphor)
                SiloVStack {
                    SiloText("CITIZEN REGISTRY", size: 13, alignment: .trailing)
                    SiloText("ARCHIVE  /  04", size: 11, ink: .cyan, alignment: .trailing, font: .terminal)
                }.padding(horizontal: 8)
            }
            SiloShape(intensity: 0.6) { .fill($0) }.frame(height: 1)
        }.frame(height: 58)
    }

    private var scales: some SiloComponent {
        SiloPanel(border: nil) {
            SiloShape(.path([.init(x: 7, y: 17), .init(x: 37, y: 17)], width: 1.6))
            SiloShape(.path([.init(x: 22, y: 12), .init(x: 22, y: 39)], width: 1.8))
            SiloShape(.fill(CGRect(x: 14, y: 38, width: 16, height: 2)))
            for x in [12.0, 32.0] {
                SiloShape(.path([.init(x: x, y: 17), .init(x: x - 6, y: 29),
                                 .init(x: x + 6, y: 29), .init(x: x, y: 17)], width: 1))
                SiloShape(.fill(CGRect(x: x - 4, y: 30, width: 8, height: 2)))
            }
        }
    }

    private var results: some SiloComponent {
        SiloVStack {
            SiloVStack(spacing: 7) {
                search.frame(height: 43)
                SiloHStack(spacing: 8) {
                    menuButton(directory.band.rawValue, id: "levels", menu: .band)
                    menuButton("SORT  /  " + directory.order.rawValue, id: "order", menu: .order)
                }
            }.padding(vertical: 8)
            if let menu = directory.menu { choices(menu) }
            SiloPanel(border: nil) {
                SiloShape(intensity: 0.81) { .fill($0) }
                columns(nil)
            }.frame(height: 26).padding(vertical: 2)
            records.frame(height: CGFloat(directory.capacity) * Self.rowHeight)
            SiloShape(intensity: 0.54) { .fill($0) }.frame(height: 1)
            footer.frame(height: .infinity)
        }.padding(horizontal: 8)
    }

    private var search: some SiloComponent {
        SiloHStack(spacing: 6) {
            SiloTextField("Name, file no. or occupation", id: "query", value: directory.query, focused: focus == "query")
            // Keep the next Tab stop alive when leaving an empty editor.
            if directory.query.isEmpty && focus != "query" && focus != "clear" {
                SiloPanel(border: nil) {
                    SiloButton("", id: "find", label: "Search", ink: .cyan)
                    SiloShape(.path((0...20).map { i in
                        let t = .pi * Double(i) / 10
                        return CGPoint(x: 21 + 7 * cos(t), y: 19 + 7 * sin(t))
                    }, width: 1.6), ink: .cyan, traceID: "search.lens")
                    SiloShape(.path([.init(x: 26, y: 24), .init(x: 33, y: 31)], width: 2),
                              ink: .cyan, traceID: "search.handle")
                }.frame(width: 48)
            } else {
                SiloButton("×", id: "clear", label: "Clear search", ink: .cyan, size: 24).frame(width: 48)
            }
        }
    }

    private func menuButton(_ title: String, id: String, menu: Directory.Menu) -> some SiloComponent {
        let active = directory.menu == menu
        let ink: Ink = active ? .background : .phosphor
        let dy: CGFloat = active ? -2 : 2
        return SiloPanel(border: nil) {
            SiloButton("", id: id, label: title, style: active ? .filled : .outline)
            SiloHStack(spacing: 4) {
                SiloText(title, ink: ink)
                SiloShape(ink: ink) { rect in
                    .path([.init(x: 1, y: rect.midY - dy), .init(x: 7, y: rect.midY + dy),
                           .init(x: 13, y: rect.midY - dy)], width: 1.5)
                }.frame(width: 16, height: 12)
            }.padding(horizontal: 10)
        }
    }

    private func choices(_ menu: Directory.Menu) -> some SiloComponent {
        let options = menu == .band ? Directory.Band.allCases.map(\.rawValue) : Directory.Order.allCases.map(\.rawValue)
        let active = menu == .band ? directory.band.rawValue : directory.order.rawValue
        let close = SiloPanel(border: nil) {
            SiloButton("CLOSE", id: "dismiss", style: .plain).frame(width: 136, height: 44)
        }.frame(width: .infinity, height: .infinity)
        return SiloPanel(border: nil) {
            SiloShape(ink: .cyan, intensity: 0.16) { .hatch($0, spacing: 5) }
            SiloHStack(alignment: .top, spacing: 8) {
                if menu == .order { close }
                SiloVStack(spacing: 1) {
                    for (index, value) in options.enumerated() {
                        SiloPanel(border: nil) {
                            SiloShape(ink: .background) { .fill($0) }
                            SiloButton(value, id: "option.\(index)", style: value == active ? .filled : .outline,
                                       ink: .cyan)
                        }.frame(height: 42)
                    }
                }
                if menu == .band { close }
            }
        }.frame(height: 4 * Self.rowHeight)
    }

    private var records: some SiloComponent {
        let visible = directory.visible
        return SiloPanel(border: nil) {
            if directory.matches.isEmpty {
                SiloVStack(alignment: .center, spacing: 16) {
                    SiloText("NO MATCHING RECORDS", size: 17, alignment: .center)
                    SiloButton("RESET FILTERS", id: "reset").frame(width: 168)
                }.padding(vertical: 30)
            } else {
                SiloScrollView("Citizen records", id: "records", height: CGFloat(directory.matches.count) * Self.rowHeight,
                               offset: directory.position * Self.rowHeight) {
                    SiloVStack {
                        // Keep the absolute scroll offset without building off-screen rows.
                        SiloSpacer().frame(height: CGFloat(visible.lowerBound) * Self.rowHeight)
                        for index in visible {
                            columns(directory.matches[index]).frame(height: Self.rowHeight)
                        }
                    }
                }
            }
        }
    }

    // Share the column widths, including the scrollbar gutter, with the heading.
    private func columns(_ person: CitizenRecord?) -> some SiloComponent {
        let name = person.map { $0.givenName + " " + $0.familyName }
        let numberWidth: CGFloat = 65
        let levelWidth: CGFloat = 50
        let arrowWidth: CGFloat = 8
        return SiloHStack {
            SiloPanel(border: nil) {
                if let person, let name {
                    if person.number == selectedNumber {
                        SiloShape(ink: .cyan, intensity: 0.24) { .fill($0) }
                        SiloShape(ink: .cyan) { .outline($0.insetBy(dx: 0.6, dy: 0.6), width: 1.2) }
                    }
                    SiloButton("", id: "file." + person.number,
                               label: "\(name), \(person.occupation), level \(person.level), file \(person.number)",
                               style: .plain)
                    SiloShape(intensity: 0.24) { rect in
                        .fill(CGRect(x: 0, y: rect.maxY - 1, width: rect.width, height: 0.7))
                    }
                }
                SiloHStack(spacing: 8) {
                    if let person, let name {
                        SiloText(person.number, size: 13, ink: .phosphor, font: .terminal).frame(width: numberWidth)
                        SiloVStack {
                            SiloText(name.uppercased(), size: 16)
                            SiloText(person.occupation, size: 13, ink: .cyan, intensity: 0.88)
                        }
                        SiloText(String(format: "%03d", person.level), alignment: .trailing, font: .terminal)
                            .frame(width: levelWidth)
                        SiloShape(.path([.init(x: 1, y: 1), .init(x: 6, y: 6), .init(x: 1, y: 11)], width: 1.3),
                                  intensity: 0.82).frame(width: arrowWidth, height: 12)
                    } else {
                        SiloText("FILE NO.", size: 12, ink: .background).frame(width: numberWidth)
                        SiloText("NAME  /  ASSIGNMENT", size: 12, ink: .background)
                        SiloText("LEVEL", size: 12, ink: .background, alignment: .trailing).frame(width: levelWidth)
                        SiloSpacer().frame(width: arrowWidth)
                    }
                }.padding(horizontal: 8)
            }
            SiloSpacer().frame(width: 11)
        }
    }

    private var footer: some SiloComponent {
        let total = directory.matches.count
        let first = total == 0 ? 0 : directory.visible.lowerBound + 1
        let last = directory.visible.upperBound
        return SiloHStack(spacing: 8) {
            SiloText(String(format: "%02d–%02d / %02d", first, last, total),
                     ink: .phosphor, font: .terminal).frame(width: 116)
            SiloProgressBar(Double(last) / Double(max(1, total)))
            SiloPanel(border: nil) {
                if directory.position > 0 { SiloButton("‹  PREV", id: "previous", style: .plain) }
            }.frame(width: 62, height: 44)
            SiloPanel(border: nil) {
                if last < total { SiloButton("NEXT  ›", id: "next", style: .plain) }
            }.frame(width: 62, height: 44)
        }
    }
}
