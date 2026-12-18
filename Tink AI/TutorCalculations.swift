import Foundation

/// Exact calculations for the supported textbook prompt formats.
enum TutorCalculations {
    static func answer(_ question: String) -> String? {
        guard question.utf8.prefix(601).count <= 600 else { return nil }
        let text = question.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if let solution = SchoolMath.answer(text) { return solution }
        if let transform = trigonometricLaplace(text) {
            return transform
        }
        if let match = text.wholeMatch(of: /how far does a ball travel when thrown at ([0-9]+(?:\.[0-9]+)?) m\/s at a ([0-9]+(?:\.[0-9]+)?)° angle on level ground[?.]?/) {
            return range(speed: match.1, angle: match.2)
        }
        if let match = text.wholeMatch(of: /find the horizontal range of a projectile launched at ([0-9]+(?:\.[0-9]+)?) m\/s, ([0-9]+(?:\.[0-9]+)?) degrees above horizontal, landing at its starting height[?.]?/) {
            return range(speed: match.1, angle: match.2)
        }
        if let match = text.wholeMatch(of: /a ball is thrown straight up at ([0-9]+(?:\.[0-9]+)?) m\/s\. find its maximum height above the launch point[?.]?/),
           let speed = Double(match.1), speed > 0, speed < 10_000 {
            let height = fixed(speed * speed / (2 * 9.81))
            return #"""
            At the highest point the vertical velocity is zero. With negligible air resistance and $g=9.81\,\mathrm{m/s^2}$, use $0=v_0^2-2gh$.

            $$h=\frac{\#(match.1)^2}{2(9.81)}\approx \#(height)\,\mathrm{m}.$$
            """#
        }
        if let match = text.replacingOccurrences(of: "$", with: "")
            .wholeMatch(of: /differentiate\s+(-?[0-9]{0,6})x\^([1-9][0-9]?)[?.]?/),
           let power = Int(match.2) {
            let coefficient = match.1.isEmpty ? 1 : match.1 == "-" ? -1 : Int(match.1) ?? 0
            let derivative = coefficient * power
            let suffix = power == 1 || derivative == 0 ? "" : power == 2 ? "x" : "x^{\(power - 1)}"
            return #"""
            Use the power rule. Multiply by the exponent and decrease the exponent by one.

            $$\frac{d}{dx}(\#(match.1)x^{\#(power)})=\#(derivative)\#(suffix).$$
            """#
        }
        return nil
    }

    private static func trigonometricLaplace(_ text: String) -> String? {
        let plain = text.replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: #"\("#, with: "")
            .replacingOccurrences(of: #"\)"#, with: "")
        guard let match = plain.wholeMatch(of: /(?:(?:find|compute|calculate|what is) +)?(?:the +)?laplace transform of +\\?(sin|cos) *\( *([+-]?(?:[0-9]{1,6}(?:\.[0-9]{1,8})?)?) *t *\) *[?.]?/) else {
            return nil
        }

        let trig = match.1
        let frequency: String
        switch match.2 {
        case "", "+": frequency = "1"
        case "-": frequency = "-1"
        default: frequency = String(match.2.drop(while: { $0 == "+" }))
        }
        if Decimal(string: frequency, locale: Locale(identifier: "en_US_POSIX")) == .zero {
            return trig == "sin"
                ? #"Since $\sin(0t)=0$, its Laplace transform is $0$ for every $s$."#
                : #"Since $\cos(0t)=1$, its Laplace transform is $\frac{1}{s}$ for $\mathrm{Re}(s)>0$."#
        }
        let magnitude = frequency.hasPrefix("-") ? String(frequency.dropFirst()) : frequency
        let square = Int64(magnitude).map { String($0 * $0) } ?? "(\(magnitude))^2"
        let numerator = trig == "sin" ? frequency : "s"
        let ruleNumerator = trig == "sin" ? "a" : "s"
        let command = "\\" + trig

        return #"""
        Use the standard unilateral Laplace transform of $\#(command)(at)$, which is $\frac{\#(ruleNumerator)}{s^2+a^2}$. Here $a=\#(frequency)$.

        $$\mathcal{L}[\#(command)(\#(frequency)t)](s)=\frac{\#(numerator)}{s^2+\#(square)},\quad \mathrm{Re}(s)>0.$$
        """#
    }

    private static func range(speed: Substring, angle: Substring) -> String? {
        guard let metersPerSecond = Double(speed), metersPerSecond > 0, metersPerSecond < 10_000,
              let degrees = Double(angle), (0...90).contains(degrees) else { return nil }
        let distance = metersPerSecond * metersPerSecond * sin(2 * degrees * .pi / 180) / 9.81
        return #"""
        Assume the ball lands at the launch height and air resistance is negligible. Its horizontal speed is $v_0\cos\theta$, and its time in the air is $2v_0\sin\theta/g$. Multiplying gives the horizontal range.

        $$R=\frac{v_0^2\sin(2\theta)}{g}=\frac{\#(speed)^2\sin(2\cdot \#(angle)^\circ)}{9.81}\approx \#(fixed(distance))\,\mathrm{m}.$$
        """#
    }

    private static func fixed(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
