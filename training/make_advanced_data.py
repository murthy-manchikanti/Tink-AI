"""Generate advanced-math examples with held-out coefficients."""
import argparse
from pathlib import Path

from make_data import examples, write_split


def advanced_examples(values, keep_exact=False):
    for a in values:
        square = f"{a}^2" if keep_exact else str(a*a)
        doubled = rf"2\cdot {a}" if keep_exact else str(2*a)
        quadrupled = rf"4\cdot {a}" if keep_exact else str(4*a)
        gaussian_exponent = rf"-\frac{{\omega^2}}{{{quadrupled}}}" if keep_exact else rf"-\omega^2/{quadrupled}"
        yield rf"Find the Laplace transform of $e^{{-{a}t}}$.", (
            rf"Integrate $e^{{-(s+{a})t}}$ from zero to infinity."
            + "\n\n"
            + rf"$$\mathcal{{L}}[e^{{-{a}t}}](s)=\frac{{1}}{{s+{a}}},\quad \mathrm{{Re}}(s)>-{a}.$$"
        )
        for trig, numerator in (("sin", str(a)), ("cos", "s")):
            yield rf"Compute the Laplace transform of $\{trig}({a}t)$.", (
                rf"Use the standard transform pair for $\{trig}(at)$ with angular frequency {a}."
                + "\n\n"
                + rf"$$\mathcal{{L}}[\{trig}({a}t)](s)=\frac{{{numerator}}}{{s^2+{square}}},\quad \mathrm{{Re}}(s)>0.$$"
            )
        yield rf"Find the inverse Laplace transform of $1/(s+{a})$.", (
            rf"Match the denominator to $s+a$, so the time-domain function is $e^{{-at}}$ with decay rate {a}."
            + "\n\n"
            + rf"$$\mathcal{{L}}^{{-1}}\left[\frac{{1}}{{s+{a}}}\right](t)=e^{{-{a}t}},\quad t\ge0.$$"
        )
        yield rf"Solve the differential equation $y'+{a}y=0$ with $y(0)=1$.", (
            rf"Separate variables to get $dy/y=-{a}\,dt$. Integrate and use $y(0)=1$ to set $C=1$."
            + "\n\n"
            + rf"$$y(t)=e^{{-{a}t}}.$$"
        )
        yield rf"Find the Fourier transform of $e^{{-{a}|t|}}$ using the kernel $e^{{-i\omega t}}$.", (
            rf"Split the integral at zero. The two parts give $1/({a}-i\omega)$ and $1/({a}+i\omega)$."
            + "\n\n"
            + rf"$$\widehat f(\omega)=\frac{{{doubled}}}{{{square}+\omega^2}}.$$"
        )
        yield rf"Find the Fourier transform of $e^{{-{a}t^2}}$ with angular frequency.", (
            r"Use the Gaussian integral with the convention $\widehat f(\omega)=\int_{-\infty}^{\infty}f(t)e^{-i\omega t}\,dt$."
            + "\n\n"
            + rf"$$\widehat f(\omega)=\sqrt{{\frac{{\pi}}{{{a}}}}}e^{{{gaussian_exponent}}}.$$"
        )
    yield "What is the difference between Laplace and Fourier transforms?", (
        r"The unilateral Laplace transform uses $e^{-st}$ over $t\ge0$ and is useful for initial-value problems. "
        r"The Fourier transform uses $e^{-i\omega t}$ over the real line and describes frequency content."
    )
    yield "How do you transform a derivative with Laplace transforms?", (
        r"Write $Y(s)=\mathcal{L}[y](s)$. Integration by parts gives $\mathcal{L}[y'](s)=sY(s)-y(0)$."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--keep-exact", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    held_out = [4, 7, 10, 13, 16, 19, 21]
    coefficients = [1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18, 20]
    if args.keep_exact:
        coefficients = [value for value in range(1, 33) if value not in held_out]
    advanced = list(advanced_examples(coefficients, args.keep_exact))
    review = list(examples(23, [8, 11, 14, 17, 23, 26, 29, 35, 38], 45))
    write_split(args.output / "train.jsonl", advanced + review, 81)
    validation = list(advanced_examples(held_out[:-1], args.keep_exact))[:-2]
    write_split(args.output / "valid.jsonl", validation, 82)
