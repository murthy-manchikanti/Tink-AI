import Foundation

@main
struct SchoolMathChecks {
    static func main() {
        let block = "what is the work done on the block if it moves 10m to right on the horization at a constant velocity for 20m/s. the mass of the block is 2kg, and it is starting from rest"
        let cases = [
            (block, #"400\,\mathrm{J}"#),
            (block, "net work is $0$ J"),
            (block, "Does the interval include"),
            ("Find work for a 3 kg block initially at rest then moving at constant speed 4 m/s", #"24\,\mathrm{J}"#),
            ("Work from rest then constant speed 5 m/s?", "Does the interval include"),
            ("What is 15% of 80?", "=12"),
            ("Integrate x² dx", #"\frac{x^{3}}{3}+C"#),
            ("Find a root of x^3-2 on [1,2]", "1.25992"),
            ("Solve x^2+1=0 between -2 and 2", "same sign"),
            ("Solve y'+3y=0 with y(0)=2", "2e^{-3t}"),
            ("Laplace transform of e^{-5t}", "s+5"),
            ("Inverse Laplace transform of 1/(s+3)", "e^{-3t}"),
            ("Fourier transform of e^{-2|t|}", #"\frac{4}{4+\omega^2}"#),
            ("Fourier transform of e^{-3t²}", #"\omega^2}{12}"#),
            ("Find force for 5 kg and 3 m/s²", "approx 15"),
            ("Find kinetic energy for 4 kg at 0 m/s", "approx 0"),
            ("Find current given 6 ohms and 12 V", "approx 2"),
            ("Find pressure for 24 N and 3 m²", "approx 8"),
            ("Find wavelength for 12 Hz and 36 m/s", "approx 3"),
            ("Find speed for 40 m and 0 s", "nonzero"),
            ("Differentiate x² sin(x) using the product rule.", #"2x\sin(x)+x^{2}\cos(x)"#),
            ("Differentiate x^3*cos(2x)", #"3x^{2}\cos(2x)-2x^{3}\sin(2x)"#),
            ("Differentiate (x+1)sin(x)", #"\sin(x)+(x+1)\cos(x)"#),
            ("find the solutions for the equation x^2+4x+4", "=-2"),
            ("Solve x²+1=0", #"i\sqrt{4}"#),
            ("Solve 2(x+3)=10", #"\frac{4}{2}"#),
            ("what is the work done on the block if it moves 10m to right on the horization at a constant velocity for 20m/s", #"0\,\mathrm{J}"#),
            ("Work done by friction at constant speed?", "individual"),
            ("Find the area under y = x² from x = 0 to x = 1.", "0.333333"),
            ("What is 2 + 3 × (8 - 4)?", "14"),
            ("Calculate 1/2+1/4", "0.75"),
            ("Differentiate 7x^5", "35x^{4}"),
            ("Find the Laplace transform of sin(4t)", #"\frac{4}{s^2+16}"#)
        ]
        for (question, expected) in cases {
            let answer = TutorCalculations.answer(question) ?? "Missing answer"
            precondition(answer.contains(expected), "\(question) -> \(answer)")
        }
        let rejected = ["Laplace transform of e^{-5}t", "Find force for -5 kg and 3 m/s²", "Find force for 5 kg and 2 kg and 3 m/s²", "Find speed for 40 km and 5 s", "Differentiate x+2sin(x)", "1/0", "solve x^3=1", "work at a changing speed"]
        for question in rejected {
            precondition(TutorCalculations.answer(question) == nil, question)
        }
        var chat = ChatContext()
        func ask(_ question: String) -> String {
            let result = TutorCalculations.answer(chat.resolve(question)) ?? ""
            chat.record(question: question, answer: result)
            return result
        }
        precondition(ask("Work done on the block moving 10m at constant velocity 20m/s?").contains("0\\,"))
        precondition(ask("The mass is 2kg").contains("0\\,"))
        precondition(ask("It started from rest").contains("400\\,"))
        precondition(ask("Including acceleration").contains("400\\,"))
        precondition(ask("Actually 3 kg").contains("600\\,"))
        precondition(ask("Only the constant speed part").contains("0\\,"))
        precondition(ask("Find force for 4 kg and 3 m/s²").contains("approx 12"))
        precondition(ask("What if the mass is 5 kg?").contains("approx 15"))
        precondition(ask("Solve x+1=0").contains("frac"))
        precondition(ask("Actually 6 kg").isEmpty)
        var fresh = ChatContext()
        precondition(fresh.resolve("Actually 3 kg") == "Actually 3 kg")
        precondition(!chat.reference.contains("400"))
        print("Chat context checks passed")
        print("Passed \(cases.count + rejected.count) solver checks")
    }
}
