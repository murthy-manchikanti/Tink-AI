import Foundation

/// One value per chat. Only user text can supply quantities to the solver.
struct ChatContext {
    private(set) var problem = ""
    private enum Interval { case steady, includingAcceleration }
    private var interval: Interval?

    private func selectedProblem() -> String {
        switch interval {
        case .steady: return "Net work at constant speed"
        case .includingAcceleration: return problem + " including acceleration"
        case nil: return problem
        }
    }

    private var recent: [String] = []

    mutating func record(question: String, answer: String) {
        let turn = "Student: \(question.prefix(300))\nTutor: \(answer.prefix(460))"
        recent.append(String(decoding: turn.utf8.prefix(800), as: UTF8.self))
        if recent.count > 3 { recent.removeFirst() }
    }

    var reference: String {
        recent.joined(separator: "\n") + "\nCurrent problem: " + problem
    }

    mutating func resolve(_ question: String) -> String {
        let previous = problem
        guard question.utf8.prefix(601).count <= 600 else {
            interval = nil
            problem = ""
            return question
        }
        let text = question.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let prior = previous.lowercased()
        let units = /\b[0-9]+(?:\.[0-9]+)?\s*(m\/s(?:\^2|²)?|kg|m|s|n|v|a|hz|ohms?|ω)\b/
        let inputs = text.matches(of: units)
        let isWork = prior.contains(/\bwork\b/)
        let detail = text.contains(/^(?:and|also|actually|instead|what if|what about|suppose|change|make it|use|i meant?|it|the (?:mass|speed|velocity|acceleration|distance|block)|mass|speed|velocity|acceleration|distance|from rest|starting from rest)\b/)
            || text.wholeMatch(of: /\d+(?:\.\d+)?\s*[a-zω\/²^0-9]+[.?]?/) != nil
        let rest = text.contains(/\b(?:from rest|initially at rest|starts? at rest)\b/)
        let physics = isWork || prior.contains(/\b(?:force|mass|acceleration|speed|velocity|energy|momentum|distance|pressure|power|current|resistance|voltage|frequency|wavelength|density|ball|block|object)\b/)
        let followUp = physics && detail && (!inputs.isEmpty || (isWork && rest))
            && !text.contains(/\b(?:find|calculate|solve|differentiate|integrate|how much|what is|new problem)\b/)
        if followUp {
            guard !text.contains(/\b(?:not|never|without|another|second object|friction|instead of|by|negative|stops?)\b/),
                  !text.replacing(units, with: "").contains(where: \.isNumber)
            else { return question }
            var updated = prior.trimmingCharacters(in: CharacterSet(charactersIn: "?.!"))
            let old = updated.matches(of: units)
            // Never guess which of several speeds or masses the user corrected.
            guard !text.contains(/[-+]\s*\d|(?:^|\s)\.\d/),
                  Set(inputs.map { $0.1 }).count == inputs.count,
                  !inputs.contains(where: { input in old.filter { $0.1 == input.1 }.count > 1 })
            else { return question }
            updated = updated.replacing(units) { match in
                inputs.first { $0.1 == match.1 }?.0 ?? match.0
            }
            for input in inputs where !old.contains(where: { $0.1 == input.1 }) {
                updated += " and " + input.0
            }
            if rest && !prior.contains("from rest") { updated += " starting from rest" }
            if updated != prior.trimmingCharacters(in: CharacterSet(charactersIn: "?.!")) || inputs.count > 0 {
                guard updated.utf8.count <= 600 else { return question }
                problem = updated
                return selectedProblem()
            }
        }
        if isWork && prior.contains("constant") && prior.contains("rest") {
            if text.wholeMatch(of: /(?:only |just )?(?:the )?constant[ -](?:speed|velocity)(?: (?:part|motion|interval))?(?: only)?[.!]?/) != nil {
                interval = .steady
                return selectedProblem()
            }
            if text.wholeMatch(of: /(?:include |including |only |just )?(?:the )?(?:acceleration|speeding up|from rest)(?: (?:part|phase))?[.!]?/) != nil {
                interval = .includingAcceleration
                return selectedProblem()
            }
        }
        if !text.contains(/^(?:why|explain|show|can you|how did|what about|what if|and|also|it|that|continue|simplify|do it)\b/) {
            interval = nil
            problem = question
        }
        return question
    }
}
