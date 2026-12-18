import Foundation

/// Bounded polynomial arithmetic shared by equations, derivatives and integrals.
private struct Polynomial {
    var terms: [Double]

    init(_ values: [Double]) {
        terms = values
        while terms.count > 1 && terms.last == 0 { terms.removeLast() }
    }

    subscript(_ degree: Int) -> Double {
        degree < terms.count ? terms[degree] : 0
    }

    func adding(_ other: Self, sign: Double = 1) -> Self {
        Self((0..<max(terms.count, other.terms.count)).map { self[$0] + sign * other[$0] })
    }

    func times(_ other: Self) -> Self? {
        guard terms.count + other.terms.count <= 22 else { return nil }
        var product = [Double](repeating: 0, count: terms.count + other.terms.count - 1)
        for (i, a) in terms.enumerated() {
            for (j, b) in other.terms.enumerated() { product[i+j] += a*b }
        }
        guard product.allSatisfy({ $0.isFinite && abs($0) <= 1e12 }) else { return nil }
        return Self(product)
    }

    var derivative: Self {
        if terms.count == 1 { return Self([0]) }
        return Self((1..<terms.count).map { Double($0) * self[$0] })
    }

    var integral: Self {
        Self([0] + terms.enumerated().map { $0.element / Double($0.offset + 1) })
    }

    func value(at x: Double) -> Double {
        terms.reversed().reduce(0) { $0 * x + $1 }
    }

    var latex: String {
        var output = ""
        for degree in terms.indices.reversed() where self[degree] != 0 {
            let coefficient = self[degree]
            if coefficient < 0 { output += "-" }
            else if !output.isEmpty { output += "+" }
            if degree == 0 || abs(coefficient) != 1 { output += number(abs(coefficient)) }
            if degree > 0 { output += degree == 1 ? "x" : "x^{\(degree)}" }
        }
        return output.isEmpty ? "0" : output
    }
}

private func number(_ value: Double) -> String {
    if value == 0 { return "0" }
    return String(format: "%.12g", locale: Locale(identifier: "en_US_POSIX"), value)
}

private struct PolynomialParser {
    var input: Substring

    static func parse(_ text: String) -> Polynomial? {
        guard !text.isEmpty, text.count <= 160 else { return nil }
        var parser = Self(input: text[...])
        guard let result = parser.sum(), parser.input.isEmpty,
              result.terms.allSatisfy({ $0.isFinite && abs($0) <= 1e12 }) else { return nil }
        return result
    }

    mutating func take(_ char: Character) -> Bool {
        guard input.first == char else { return false }
        input.removeFirst()
        return true
    }

    mutating func sum() -> Polynomial? {
        guard var result = product() else { return nil }
        while input.first == "+" || input.first == "-" {
            let sign = input.removeFirst() == "+" ? 1.0 : -1.0
            guard let next = product() else { return nil }
            result = result.adding(next, sign: sign)
        }
        return result
    }

    mutating func product() -> Polynomial? {
        guard var result = factor() else { return nil }
        while let symbol = input.first, "*/x(".contains(symbol) {
            let divide = take("/")
            if !divide { _ = take("*") }
            guard let next = factor() else { return nil }
            if divide {
                guard next.terms.count == 1, next[0] != 0 else { return nil }
                result = Polynomial(result.terms.map { $0 / next[0] })
            } else {
                guard let product = result.times(next) else { return nil }
                result = product
            }
        }
        return result
    }

    mutating func factor() -> Polynomial? {
        let negative = take("-")
        if !negative { _ = take("+") }
        let base: Polynomial
        if take("(") {
            guard let inner = sum(), take(")") else { return nil }
            base = inner
        } else if take("x") {
            base = Polynomial([0, 1])
        } else {
            let digits = input.prefix { $0.isNumber || $0 == "." }
            guard let value = Double(digits), value.isFinite else { return nil }
            input = input.dropFirst(digits.count)
            base = Polynomial([value])
        }
        var exponent = 1
        if take("^") {
            let digits = input.prefix { $0.isNumber }
            guard let power = Int(digits), power <= 20 else { return nil }
            exponent = power
            input = input.dropFirst(digits.count)
        }
        var result = Polynomial([negative ? -1 : 1])
        for _ in 0..<exponent {
            guard let product = result.times(base) else { return nil }
            result = product
        }
        return result
    }
}

enum SchoolMath {
    static func answer(_ question: String) -> String? {
        guard !question.hasPrefix("."), !question.hasSuffix("!") else { return nil }
        let text = question.trimmingCharacters(in: CharacterSet(charactersIn: "?.!"))
            .replacingOccurrences(of: "²", with: "^2")
            .replacingOccurrences(of: "³", with: "^3")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: #"\sin"#, with: "sin")
            .replacingOccurrences(of: #"\cos"#, with: "cos")
            .replacingOccurrences(of: #"\("#, with: "")
            .replacingOccurrences(of: #"\)"#, with: "")
            .replacing(/\^\{([0-9]+)\}/) { "^" + $0.1 }
        if let answer = PhysicsSolver.answer(text) { return answer }
        if let answer = AdvancedMath.answer(text) { return answer }
        if let match = text.wholeMatch(of: /(?:what is |find |calculate )?([0-9]+(?:\.[0-9]+)?)\s*(?:%|percent) of (-?[0-9]+(?:\.[0-9]+)?)/),
           let percent = Double(match.1), let amount = Double(match.2) {
            let result = percent / 100 * amount
            guard result.isFinite else { return nil }
            return "Divide the percentage by 100 and multiply by the amount.\n\n$$\\frac{\(match.1)}{100}\\times(\(match.2))=\(number(result)).$$"
        }
        if let match = text.wholeMatch(of: /(?:integrate|(?:find )?(?:the )?(?:indefinite )?integral of) (.+?)(?:\s*dx)?/),
           let polynomial = PolynomialParser.parse(match.1.filter { !$0.isWhitespace }) {
            let antiderivative = polynomial.integral
            let check = antiderivative.derivative
            guard polynomial.terms.indices.allSatisfy({
                abs(check[$0] - polynomial[$0]) <= 1e-12 * max(1, abs(polynomial[$0]))
            }) else { return nil }
            var terms = ""
            for i in polynomial.terms.indices.reversed() where polynomial[i] != 0 {
                if polynomial[i] < 0 { terms += "-" }
                else if !terms.isEmpty { terms += "+" }
                let coefficient = abs(polynomial[i])
                let power = i == 0 ? "x" : "x^{\(i+1)}"
                let top = (coefficient == 1 ? "" : number(coefficient)) + power
                terms += i == 0 ? top : "\\frac{\(top)}{\(i+1)}"
            }
            let result = terms.isEmpty ? "C" : terms + "+C"
            return "Increase each exponent by one and divide by the new exponent. Add the integration constant.\n\n$$\\int(\(polynomial.latex))\\,dx=\(result).$$"
        }
        if let match = text.wholeMatch(of: /(?:find (?:a |the )?root of|solve) (.+?) (?:on|in|between) \[?(-?[0-9]+(?:\.[0-9]+)?)\s*(?:,|and)\s*(-?[0-9]+(?:\.[0-9]+)?)\]?/),
           let lower = Double(match.2), let upper = Double(match.3), lower < upper,
           abs(lower) <= 1000, abs(upper) <= 1000 {
            let sides = match.1.filter { !$0.isWhitespace }.components(separatedBy: "=")
            guard sides.count <= 2, let lhs = PolynomialParser.parse(sides[0]),
                  let rhs = PolynomialParser.parse(sides.count == 2 ? sides[1] : "0") else { return nil }
            return bisect(lhs.adding(rhs, sign: -1), lower, upper)
        }
        if text.contains(/\bwork\b/), text.contains(/\bconstant (?:velocity|speed)\b/),
           !text.contains(/\b(?:not|nonconstant|variable|changing)\b/) {
            if text.contains(/\b(?:from rest|initially (?:at rest|stationary)|starts? at rest|comes? to rest|stops?|accelerates?|slows? down|speeds? up)\b/) {
                return workAcrossIntervals(text)
            }
            guard !text.contains(/\binitially\b/) else { return nil }
            if text.contains(/\b(?:by|friction|applied|gravity|tension|normal force)\b/) {
                return "Constant speed fixes the **net** work at $0$ J. For an individual constant force, use $W=Fd\\cos\\theta$. Which force, magnitude and angle are given?"
            }
            return #"""
            For a fixed-mass object, constant speed means its kinetic energy stays the same. The work–energy theorem gives

            $$W_{\mathrm{net}}=\Delta K=\frac{1}{2}m(v_f^2-v_i^2)=0\,\mathrm{J}.$$

            Individual forces can still do work. To find the work of one force, we need its component along the displacement.
            """#
        }

        if let match = text.wholeMatch(of: /(?:differentiate |(?:find |what is )?(?:the )?derivative of |d\/dx *)(.+?)(?: using (?:the )?(?:power|product|chain) rule| with respect to x)?/) {
            return derivative(match.1.filter { !$0.isWhitespace })
        }
        if let match = text.wholeMatch(of: /(?:find the area under y *= *|integrate )(.+?) from (?:x *= *)?(-?[0-9]+) to (?:x *= *)?(-?[0-9]+)/),
           let polynomial = PolynomialParser.parse(match.1.filter { !$0.isWhitespace }),
           let a = Double(match.2), let b = Double(match.3), abs(a) <= 1000, abs(b) <= 1000 {
            if text.hasPrefix("find the area"), (a > b || a < 0 || polynomial.terms.contains(where: { $0 < 0 })) { return nil }
            let result = polynomial.integral.value(at: b) - polynomial.integral.value(at: a)
            return "Use the power rule to integrate each term. Subtract the antiderivative at the lower bound from its value at the upper bound.\n\n$$\\int_{\(match.2)}^{\(match.3)}(\(polynomial.latex))\\,dx\\approx \(number(result)).$$"
        }
        let equation = text.replacing(/^(?:find (?:the )?(?:solutions?|roots?|zeros?) (?:for|of|to) |solve(?: for x)? *:? *)(?:the )?(?:quadratic )?(?:equation *)?/) { _ in "" }
        let compact = equation.filter { !$0.isWhitespace }
        if compact.contains("x"), equation != text || compact.contains("=") {
            let sides = compact.components(separatedBy: "=")
            guard sides.count <= 2, let lhs = PolynomialParser.parse(sides[0]),
                  let rhs = PolynomialParser.parse(sides.count == 2 ? sides[1] : "0") else { return nil }
            return roots(lhs.adding(rhs, sign: -1), implicit: sides.count == 1)
        }
        let arithmetic = text.replacing(/^(?:what is|calculate|evaluate|compute) +/) { _ in "" }
        if !arithmetic.contains("x"), !arithmetic.contains(/[0-9]\s+[0-9]/),
           let result = PolynomialParser.parse(arithmetic.filter { !$0.isWhitespace }) {
            return "Apply parentheses and powers first, then multiplication and division, then addition and subtraction.\n\n**Result**  \(number(result[0]))"
        }
        return nil
    }

    private static func workAcrossIntervals(_ text: String) -> String {
        let steady = "During constant-speed motion alone, the net work is $0$ J."
        let clarify = "Does the interval include the change in speed, or only the constant-speed motion?"
        let masses = text.matches(of: /\b([0-9]+(?:\.[0-9]+)?)\s*kg\b/)
        let speeds = text.matches(of: /\b([0-9]+(?:\.[0-9]+)?)\s*m\/s\b(?!\^)/)
        guard text.contains(/\b(?:from rest|initially (?:at rest|stationary)|starts? at rest)\b/),
              !text.contains(/\b(?:comes? to rest|stops?|friction|gravity|tension|applied|by|slows? down)\b/),
              masses.count == 1, speeds.count == 1,
              let mass = Double(masses[0].1), mass > 0, mass <= 1e12,
              let speed = Double(speeds[0].1), speed > 0, speed <= 1e6,
              !text.contains(/(?:^|[\s+-])\.[0-9]|[-+][0-9]/) else {
            return "\(steady) When speed changes, use $W_{\\mathrm{net}}=\\Delta K$. Individual forces may do different amounts of work. \(clarify)"
        }
        let joules = mass * speed * speed / 2
        if text.hasSuffix(" including acceleration") {
            return "Including the acceleration from rest, the net work equals the increase in kinetic energy.\n\n$$W_{\\mathrm{net}}=\\frac{1}{2}(\(masses[0].1))(\(speeds[0].1))^2=\(number(joules))\\,\\mathrm{J}.$$"
        }
        return #"""
        Starting from rest and moving at \#(speeds[0].1) m/s require a change in speed. The velocity cannot be constant throughout both stages.

        If the interval includes speeding up from rest to \#(speeds[0].1) m/s, the work–energy theorem gives

        $$W_{\mathrm{net}}=\frac{1}{2}m(v_f^2-v_i^2)=\frac{1}{2}(\#(masses[0].1))(\#(speeds[0].1)^2-0^2)=\#(number(joules))\,\mathrm{J}.$$

        \#(steady) The distance does not affect the change in kinetic energy.

        \#(clarify)
        """#
    }

    private static func bisect(_ polynomial: Polynomial, _ lower: Double, _ upper: Double) -> String {
        var left = lower
        var right = upper
        let start = polynomial.value(at: left)
        let end = polynomial.value(at: right)
        if start == 0 || end == 0 {
            return "An endpoint satisfies the equation. $x=\(number(start == 0 ? left : right))$."
        }
        guard start.sign != end.sign else {
            return "The endpoint values have the same sign. Bisection needs an interval with opposite signs. Roots may still exist inside."
        }
        for _ in 0..<64 {
            let midpoint = (left + right) / 2
            let value = polynomial.value(at: midpoint)
            if value == 0 || right - left < 1e-10 { break }
            if value.sign == start.sign { left = midpoint } else { right = midpoint }
        }
        let root = (left + right) / 2
        let residual = abs(polynomial.value(at: root))
        return "Bisect the interval, keeping the half that brackets a zero. One approximate root is $x\\approx \(number(root))$. Substitution gives an absolute residual of \(number(residual))."
    }

    private static func derivative(_ input: String) -> String? {
        if let polynomial = PolynomialParser.parse(input) {
            return "Use the power rule on each term. A constant differentiates to zero.\n\n$$\\frac{d}{dx}(\(polynomial.latex))=\(polynomial.derivative.latex).$$"
        }
        guard let match = input.wholeMatch(of: /(.*?)(sin|cos)\((.+)\)/),
              let inner = PolynomialParser.parse(String(match.3)) else { return nil }
        var factor = String(match.1)
        if factor.hasSuffix("*") { factor.removeLast() }
        if !factor.isEmpty && (factor.last == "+" || factor.last == "-" || factor.last == "/") { return nil }
        var depth = 0
        for (index, symbol) in factor.enumerated() {
            if symbol == "(" { depth += 1 }
            if symbol == ")" { depth -= 1 }
            if depth == 0 && index > 0 && (symbol == "+" || symbol == "-") { return nil }
        }
        guard let outer = PolynomialParser.parse(factor.isEmpty ? "1" : factor),
              let product = outer.times(inner.derivative) else { return nil }
        let sine = match.2 == "sin"
        let trig = "\\\(match.2)(\(inner.latex))"
        let other = (sine ? "\\cos" : "\\sin") + "(\(inner.latex))"
        let signed = sine ? product : Polynomial(product.terms.map { -$0 })
        func term(_ p: Polynomial, _ function: String) -> String {
            if p.latex == "0" { return "" }
            if p.latex == "1" { return function }
            if p.latex == "-1" { return "-" + function }
            return (p.terms.filter { $0 != 0 }.count > 1 ? "(\(p.latex))" : p.latex) + function
        }
        let first = term(outer.derivative, trig)
        let second = term(signed, other)
        let plus = first.isEmpty || second.isEmpty || second.hasPrefix("-") ? "" : "+"
        let result = first + plus + second
        return "Use the product rule $(uv)'=u'v+uv'$ with $u=\(outer.latex)$ and $v=\(trig)$. Here $u'=\(outer.derivative.latex)$. For $v'$, multiply the trigonometric derivative by the inner derivative $\(inner.derivative.latex)$.\n\n$$\\frac{d}{dx}[\\left(\(outer.latex)\\right)\(trig)]=\(result.isEmpty ? "0" : result).$$"
    }

    private static func roots(_ p: Polynomial, implicit: Bool) -> String? {
        guard p.terms.count <= 3 else { return nil }
        let introduction = implicit ? "Assuming the expression equals zero, solve" : "Collect terms on one side to get"
        let start = "\(introduction) $\(p.latex)=0$.\n\n"
        let a = p[2], b = p[1], c = p[0]
        if a == 0 {
            if b == 0 { return start + (c == 0 ? "Every real number is a solution." : "There is no solution.") }
            return start + "Isolate $x$ by subtracting the constant and dividing by the coefficient of $x$.\n\n$$x=\\frac{\(number(-c))}{\(number(b))}.$$"
        }
        let d = b*b - 4*a*c
        let rule = "The discriminant is $b^2-4ac=\(number(d))$. "
        if d == 0 {
            return start + rule + "There is one repeated root.\n\n$$x=\\frac{-b}{2a}=\(number(-b/(2*a))).$$"
        }
        let radical = (d < 0 ? "i" : "") + "\\sqrt{\(number(abs(d)))}"
        return start + rule + "Apply the quadratic formula.\n\n$$x=\\frac{\(number(-b))\\pm \(radical)}{\(number(2*a))}.$$"
    }
}
