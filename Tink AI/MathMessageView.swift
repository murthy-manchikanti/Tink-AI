import SwiftUI
@_spi(Textual) import SwiftUIMath

struct MathMessageView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .paragraph(let parts):
                    if parts.count == 1, case .prose(let prose) = parts[0] {
                        Text(markdown(prose)).textSelection(.enabled)
                    } else {
                        InlineFlow {
                            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                                switch part {
                                case .prose(let prose):
                                    let words = markdown(prose).characters.split(separator: " ")
                                    ForEach(Array(words.enumerated()), id: \.offset) { wordIndex, word in
                                        Text(AttributedString(word)).textSelection(.enabled)
                                            .layoutValue(key: InlineSpacing.self,
                                                         value: wordIndex == 0 && prose.first?.isWhitespace == false ? 0 : 3)
                                    }
                                case .inline(let expression):
                                    equation(expression, style: .text, size: 15)
                                default:
                                    EmptyView()
                                }
                            }
                        }
                    }
                case .display(let expression):
                    ViewThatFits(in: .horizontal) {
                        displayEquation(expression)
                        ScrollView(.horizontal) { displayEquation(expression) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                case .code(let code):
                    ScrollView(.horizontal) {
                        Text(code).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                            .padding(8)
                    }
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
    }

    private enum Block {
        case paragraph([MathContent.Part])
        case display(String)
        case code(String)
    }

    private var blocks: [Block] {
        var result: [Block] = []
        var paragraph: [MathContent.Part] = []

        func finishParagraph() {
            if !paragraph.isEmpty { result.append(.paragraph(paragraph)) }
            paragraph.removeAll()
        }

        for part in MathContent.parse(text) {
            switch part {
            case .prose(let prose):
                for (offset, line) in prose.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                    if offset > 0 { finishParagraph() }
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if MathContent.isBoxedExpression(trimmed) {
                        finishParagraph()
                        result.append(.display(trimmed))
                    } else if !trimmed.isEmpty {
                        paragraph.append(.prose(String(line)))
                    }
                }
            case .inline:
                paragraph.append(part)
            case .display(let expression):
                finishParagraph()
                result.append(.display(expression))
            case .code(let code):
                finishParagraph()
                result.append(.code(code))
            }
        }
        finishParagraph()
        return result
    }

    private func markdown(_ text: String) -> AttributedString {
        // Display model-generated link text without creating interactive links.
        var styled = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
        styled.link = nil
        return styled
    }

    private func displayEquation(_ expression: String) -> some View {
        equation(expression, style: .display, size: 20)
            .fixedSize()
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
    }

    @ViewBuilder
    private func equation(_ expression: String, style: Math.TypesettingStyle, size: CGFloat) -> some View {
        let latex = MathContent.renderableExpression(expression)
        let font = Math.Font(name: .latinModern, size: size)
        let bounds = Math.typographicBounds(for: latex, fitting: .unspecified, font: font, style: style)
        let isBoxed = MathContent.isBoxedExpression(expression)
        let inset: CGFloat = isBoxed ? 5 : 0
        if bounds.width > 0 {
            Math(latex)
                .mathFont(font)
                .mathTypesettingStyle(style)
                .accessibilityLabel(Text(expression))
                .padding(inset)
                .overlay {
                    if isBoxed {
                        Rectangle().strokeBorder(.primary.opacity(0.65))
                    }
                }
                // Canvas defaults to its bottom edge for text baseline alignment.
                .alignmentGuide(.firstTextBaseline) { dimensions in
                    dimensions.height - bounds.descent - inset
                }
        } else {
            Text(expression).font(.system(.body, design: .monospaced)).textSelection(.enabled)
        }
    }
}

private nonisolated struct InlineSpacing: LayoutValueKey {
    static let defaultValue: CGFloat = 3
}

private struct InlineFlow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(fitting: proposal.width, subviews: subviews)
        return CGSize(width: rows.map(\.width).max() ?? 0,
                      height: rows.reduce(0) { $0 + $1.ascent + $1.descent } + CGFloat(max(0, rows.count - 1)) * 4)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for row in rows(fitting: proposal.width, subviews: subviews) {
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: top + row.ascent - item.baseline),
                                           anchor: .topLeading, proposal: item.proposal)
            }
            top += row.ascent + row.descent + 4
        }
    }

    private struct Row {
        var items: [(index: Int, x: CGFloat, baseline: CGFloat, proposal: ProposedViewSize)] = []
        var width: CGFloat = 0
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
    }

    private func rows(fitting width: CGFloat?, subviews: Subviews) -> [Row] {
        let limit = width ?? .infinity
        var result: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let ideal = subviews[index].sizeThatFits(.unspecified)
            let proposal = ProposedViewSize(width: min(ideal.width, limit), height: nil)
            let size = subviews[index].dimensions(in: proposal)
            let baseline = size[VerticalAlignment.firstTextBaseline]
            let gap = subviews[index][InlineSpacing.self]
            if !row.items.isEmpty && row.width + gap + size.width > limit {
                result.append(row)
                row = Row()
            }
            let x = row.items.isEmpty ? 0 : row.width + gap
            row.items.append((index, x, baseline, proposal))
            row.width = x + size.width
            row.ascent = max(row.ascent, baseline)
            row.descent = max(row.descent, size.height - baseline)
        }
        if !row.items.isEmpty { result.append(row) }
        return result
    }
}
