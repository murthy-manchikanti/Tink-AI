import Foundation

enum MathContent {
    enum Part: Equatable {
        case prose(String)
        case code(String)
        case inline(String)
        case display(String)
    }

    // Code spans take precedence over math, even while a fenced example is streaming.
    private static let tokens = try! NSRegularExpression(pattern: #"""
        (?<code>```[^\n]*\n[\s\S]*?(?:```|\z)|`[^`\n]+`)
        |(?<display>(?<![\\$])\$\$(?!\$)[\s\S]+?(?<![\\$])\$\$(?!\$)|(?<!\\)\\\[[\s\S]+?(?<!\\)\\\])
        |(?<environmentBlock>(?<!\\)\\begin\{(?<environment>align\*?|aligned|equation\*?|split|cases)\}[\s\S]+?\\end\{\k<environment>\})
        |(?<inline>(?<![\\$])\$(?![\s$])(?:\\[^\n]|[^\\$\n])+?(?<!\s)\$(?![$\p{L}\d])|(?<!\\)\\\([^\n]+?(?<!\\)\\\))
        """#, options: [.allowCommentsAndWhitespace])

    private static let stackedOperators = try! NSRegularExpression(
        pattern: #"(?<!\\)\\(lim(?:inf|sup)?|sum|prod|coprod|i{0,3}int|oint)(?:\s*\\limits)?(?=\s*[_^])"#
    )

    private static let boxedCommand = try! NSRegularExpression(pattern: #"(?<!\\)\\boxed(?=\s*\{)"#)

    static func isBoxedExpression(_ text: String) -> Bool {
        guard text.hasPrefix(#"\boxed{"#) else { return false }
        var depth = 1
        var escaped = false
        let body = text.dropFirst(#"\boxed{"#.count)
        for index in body.indices {
            let character = body[index]
            if escaped {
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth == 0 { return body.index(after: index) == body.endIndex }
            }
        }
        return false
    }

    static func renderableExpression(_ expression: String) -> String {
        // SwiftUIMath does not parse \boxed. Keep its grouped content so nested
        // fractions and subscripts still render, and draw the border in SwiftUI.
        let unboxed = boxedCommand.stringByReplacingMatches(
            in: expression, range: NSRange(expression.startIndex..., in: expression), withTemplate: ""
        )
        // SwiftUIMath 0.1.0 can clip stacked operator limits. Side placement
        // retains the bounds and allows the renderer to size the whole equation.
        return stackedOperators.stringByReplacingMatches(
            in: unboxed,
            range: NSRange(unboxed.startIndex..., in: unboxed),
            withTemplate: #"\\$1\\nolimits"#
        )
    }

    static func parse(_ text: String) -> [Part] {
        let source = text as NSString
        var parts: [Part] = []
        var cursor = 0

        for match in tokens.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            if cursor < match.range.location {
                parts.append(.prose(source.substring(with: NSRange(location: cursor, length: match.range.location - cursor))))
            }

            let raw = source.substring(with: match.range)
            if match.range(withName: "code").location != NSNotFound {
                if raw.hasPrefix("```"), let newline = raw.firstIndex(of: "\n") {
                    let body = String(raw[raw.index(after: newline)...])
                    parts.append(.code(body.hasSuffix("```") ? String(body.dropLast(3)) : body))
                } else {
                    parts.append(.code(String(raw.dropFirst().dropLast())))
                }
            } else if match.range(withName: "environmentBlock").location != NSNotFound {
                parts.append(.display(displayExpression(raw)))
            } else {
                let isDisplay = match.range(withName: "display").location != NSNotFound
                let delimiterLength = isDisplay || raw.hasPrefix("\\") ? 2 : 1
                let expression = String(raw.dropFirst(delimiterLength).dropLast(delimiterLength))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if expression.isEmpty {
                    parts.append(.prose(raw))
                } else {
                    parts.append(isDisplay ? .display(displayExpression(expression)) : .inline(expression))
                }
            }
            cursor = NSMaxRange(match.range)
        }

        if cursor < source.length {
            parts.append(.prose(source.substring(from: cursor)))
        }
        return parts
    }

    private static func displayExpression(_ expression: String) -> String {
        for name in ["align", "align*", "equation", "equation*"] {
            let opening = "\\begin{\(name)}"
            let closing = "\\end{\(name)}"
            guard expression.hasPrefix(opening), expression.hasSuffix(closing) else { continue }
            let body = expression.dropFirst(opening.count).dropLast(closing.count)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return name.hasPrefix("align") ? "\\begin{aligned}\(body)\\end{aligned}" : body
        }
        return expression
    }
}
