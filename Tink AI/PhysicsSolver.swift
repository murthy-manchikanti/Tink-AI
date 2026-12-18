import Foundation

/// SI quantities only. Reject ambiguous units and extra inputs before choosing a law.
enum PhysicsSolver {
    private struct Law {
        let targets: [String]
        let units: [String]
        let formula: String
        let unit: String
        let evaluate: (Double, Double) -> Double
    }

    private static let laws = [
        Law(targets: ["force", "net force"], units: ["kg", "m/s^2"], formula: "F=ma", unit: "N", evaluate: *),
        Law(targets: ["acceleration"], units: ["n", "kg"], formula: "a=F/m", unit: "m/s^2", evaluate: /),
        Law(targets: ["mass"], units: ["n", "m/s^2"], formula: "m=F/a", unit: "kg", evaluate: /),
        Law(targets: ["kinetic energy"], units: ["kg", "m/s"], formula: "K=mv^2/2", unit: "J") { $0 * $1 * $1 / 2 },
        Law(targets: ["momentum"], units: ["kg", "m/s"], formula: "p=mv", unit: "kg\\,m/s", evaluate: *),
        Law(targets: ["average speed", "speed"], units: ["m", "s"], formula: "v=d/t", unit: "m/s", evaluate: /),
        Law(targets: ["distance"], units: ["m/s", "s"], formula: "d=vt", unit: "m", evaluate: *),
        Law(targets: ["current"], units: ["v", "ohm"], formula: "I=V/R", unit: "A", evaluate: /),
        Law(targets: ["voltage"], units: ["a", "ohm"], formula: "V=IR", unit: "V", evaluate: *),
        Law(targets: ["resistance"], units: ["v", "a"], formula: "R=V/I", unit: "\\Omega", evaluate: /),
        Law(targets: ["power", "electric power"], units: ["v", "a"], formula: "P=VI", unit: "W", evaluate: *),
        Law(targets: ["power", "average power"], units: ["j", "s"], formula: "P=E/t", unit: "W", evaluate: /),
        Law(targets: ["frequency"], units: ["m/s", "m"], formula: "f=v/\\lambda", unit: "Hz", evaluate: /),
        Law(targets: ["wavelength"], units: ["m/s", "hz"], formula: "\\lambda=v/f", unit: "m", evaluate: /),
        Law(targets: ["wave speed"], units: ["hz", "m"], formula: "v=f\\lambda", unit: "m/s", evaluate: *),
        Law(targets: ["pressure"], units: ["n", "m^2"], formula: "P=F/A", unit: "Pa", evaluate: /),
        Law(targets: ["density"], units: ["kg", "m^3"], formula: "\\rho=m/V", unit: "kg/m^3", evaluate: /)
    ]

    static func answer(_ text: String) -> String? {
        guard text.contains(where: \.isNumber), !text.contains(/(?:^|[^\d])\.\d/) else { return nil }
        let normalized = text.replacingOccurrences(of: "ω", with: "ohm")
            .replacingOccurrences(of: "ohms", with: "ohm")
        let quantities = normalized.matches(of: /\b([0-9]+(?:\.[0-9]+)?)\s*(m\/s\^2|m\/s|m\^2|m\^3|ohm|kg|hz|[nmasjv])\b/)
        guard quantities.count == 2 else { return nil }
        var remaining = normalized
        var inputs: [String: String] = [:]
        var values: [String: Double] = [:]
        for match in quantities.reversed() {
            guard let value = Double(match.1), value.isFinite else { return nil }
            inputs[String(match.2)] = String(match.1)
            values[String(match.2)] = value
            remaining.removeSubrange(match.range)
        }
        guard values.count == 2, !remaining.contains(where: { "+-/^".contains($0) }), !remaining.contains(where: \.isNumber) else { return nil }
        let words = remaining.split { !$0.isLetter }.map(String.init)
        let filler: Set<String> = [
            "a", "an", "the", "of", "on", "at", "in", "for", "and", "with", "if", "from", "over",
            "is", "what", "its", "it", "has", "find", "calculate", "determine", "given", "compute",
            "object", "body", "ball", "block", "car", "moves", "moving", "traveling", "travels",
            "acts", "across", "resistor", "circuit", "wave", "constant", "through", "takes"
        ]
        let labels = ["kg": ["mass"], "n": ["net force", "force"], "m/s": ["speed", "velocity"],
                      "m/s^2": ["acceleration"], "s": ["time"], "m": ["distance", "wavelength"],
                      "a": ["current"], "v": ["voltage"], "ohm": ["resistance"], "hz": ["frequency"],
                      "j": ["energy", "work"], "m^2": ["area"], "m^3": ["volume"]]
        for law in laws {
            guard let first = values[law.units[0]], let second = values[law.units[1]] else { continue }
            var phrase = " " + words.joined(separator: " ") + " "
            guard let target = law.targets.first(where: { phrase.contains(" \($0) ") }) else { continue }
            phrase = phrase.replacingOccurrences(of: " \(target) ", with: " ")
            for unit in law.units {
                for label in labels[unit] ?? [] {
                    phrase = phrase.replacingOccurrences(of: " \(label) ", with: " ")
                }
            }
            guard phrase.split(separator: " ").allSatisfy({ filler.contains(String($0)) }) else { continue }
            let result = law.evaluate(first, second)
            guard result.isFinite else {
                return second == 0 ? "The denominator must be nonzero. Check the given values." : nil
            }
            let formatted = String(format: "%.10g", locale: Locale(identifier: "en_US_POSIX"), result)
            let given = law.units.compactMap { inputs[$0] }
            return "Use $\(law.formula)$ for \(target). Substitute \(given[0]) and \(given[1]) in SI units, respectively.\n\n$$\(law.formula)\\approx \(formatted)\\,\\mathrm{\(law.unit)}.$$"
        }
        return nil
    }
}
