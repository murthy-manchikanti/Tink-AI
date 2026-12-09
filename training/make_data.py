"""Create reproducible, synthetic chat examples for Tink's local tutor."""
import argparse
import json
import math
from pathlib import Path
from random import Random

INSTRUCTIONS = "You are Tink, a math and physics tutor. Show a short worked solution with units. Use LaTeX for equations. Decline unrelated requests."


def examples(seed, speeds, count):
    rng = Random(seed)
    for _ in range(count):
        speed = rng.choice(speeds)
        angle = rng.choice([15, 25, 30, 35, 40, 45, 50, 55, 60, 65, 75])
        distance = speed**2 * math.sin(math.radians(2 * angle)) / 9.81
        question = rng.choice([
            f"How far does a ball travel when thrown at {speed} m/s at a {angle}° angle on level ground?",
            f"Find the horizontal range of a projectile launched at {speed} m/s, {angle} degrees above horizontal, landing at its starting height.",
            f"A ball leaves the ground at {speed} m/s and {angle}° above horizontal. How far away does it land?",
        ])
        yield question, (
            r"Assume no air resistance and equal launch and landing heights. "
            r"Horizontal speed is $v_0\cos\theta$ and flight time is $2v_0\sin\theta/g$. "
            r"Multiplying gives the range $R=v_0^2\sin(2\theta)/g$."
            f"\n\n$$R=\\frac{{{speed}^2\\sin({2 * angle}^\\circ)}}{{9.81}}"
            f"\\approx {distance:.1f}\\,\\mathrm{{m}}.$$"
        )

        v = rng.randint(5, 35)
        yield f"A ball is thrown straight up at {v} m/s. Find its maximum height above the launch point.", (
            r"At the top, vertical velocity is zero. Using $0=v_0^2-2gh$, solve for $h$."
            f"\n\n$$h=\\frac{{{v}^2}}{{2(9.81)}}\\approx {v**2 / 19.62:.1f}\\,\\mathrm{{m}}.$$"
        )

        power = rng.randint(2, 9)
        coefficient = rng.randint(2, 12)
        yield f"Differentiate ${coefficient}x^{power}$.", (
            r"Use the power rule $\frac{d}{dx}x^n=nx^{n-1}$ and keep the constant factor."
            f"\n\n$$\\frac{{d}}{{dx}}({coefficient}x^{power})={coefficient * power}x^{power - 1}.$$"
        )
        yield f"Find the indefinite integral of ${coefficient}x^{power}$.", (
            r"Increase the exponent by one, divide by the new exponent, and add the constant $C$."
            f"\n\n$$\\int {coefficient}x^{power}\\,dx=\\frac{{{coefficient}}}{{{power + 1}}}x^{power + 1}+C.$$"
        )

        mass, force = rng.randint(2, 15), rng.randint(10, 60)
        yield f"A net force of {force} N acts on a {mass} kg object. What is the acceleration?", (
            r"Newton's second law is $F=ma$. Divide the net force by the mass."
            f"\n\n$$a=\\frac{{{force}}}{{{mass}}}\\approx {force / mass:.2f}\\,\\mathrm{{m/s^2}}.$$"
        )

    for topic in ("a movie review", "a recipe for pancakes", "a travel itinerary", "a fashion blog",
                  "a business email", "a restaurant recommendation", "a song about summer"):
        yield f"Write {topic}.", "I can help with math and physics. What concept or problem would you like to work through?"
    yield "How far does a thrown ball travel?", (
        "What are the launch speed, launch angle, and landing height relative to where the ball was launched? "
        "Those determine the flight time and horizontal range."
    )
    yield "Why does horizontal velocity stay constant for a projectile?", (
        "With negligible air resistance, gravity acts vertically. The horizontal force is zero, "
        "so Newton's second law gives zero horizontal acceleration and a constant horizontal velocity."
    )


def write_split(path, rows, seed):
    rows = list(dict.fromkeys(rows))
    Random(seed).shuffle(rows)
    with path.open("w") as output:
        for question, answer in rows:
            messages = [
                {"role": "user", "content": f"{INSTRUCTIONS}\n\nQuestion: {question}"},
                {"role": "assistant", "content": answer},
            ]
            output.write(json.dumps({"messages": messages}, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    write_split(args.output / "train.jsonl", examples(23, [8, 11, 14, 17, 23, 26, 29, 35, 38], 190), 23)
    write_split(args.output / "valid.jsonl", examples(73, [12, 15, 20, 22, 32, 34], 14), 73)
