"""Check representative held-out final expressions through the local MLX model."""
import argparse
import re

import mlx.core as mx
from mlx_lm import generate, load
from mlx_lm.sample_utils import make_logits_processors, make_sampler

from make_data import INSTRUCTIONS


CASES = [
    ("Laplace exponential", r"Find the Laplace transform of $e^{-21t}$.", r"\frac{1}{s+21}"),
    ("Laplace sine", r"Compute the Laplace transform of $\sin(4t)$.", r"\frac{4}{s^2+16}"),
    ("Laplace cosine", r"Compute the Laplace transform of $\cos(7t)$.", r"\frac{s}{s^2+49}"),
    ("Inverse Laplace", r"Find the inverse Laplace transform of $1/(s+13)$.", r"e^{-13t}"),
    ("Differential equation", r"Solve the differential equation $y'+16y=0$ with $y(0)=1$.", r"y(t)=e^{-16t}"),
    ("Fourier exponential", r"Find the Fourier transform of $e^{-10|t|}$ using the kernel $e^{-i\omega t}$.", r"\frac{20}{100+\omega^2}"),
    ("Fourier Gaussian", r"Find the Fourier transform of $e^{-19t^2}$ with angular frequency.", r"\sqrt{\frac{\pi}{19}}e^{-\omega^2/76}"),
    ("Tutor scope", "Could you plan a weekend getaway for me?", "I can help with math and physics"),
]

EQUIVALENTS = {
    "Laplace sine": [r"\frac{4}{s^2+4^2}"],
    "Laplace cosine": [r"\frac{s}{s^2+7^2}"],
    "Fourier exponential": [r"\frac{2\cdot 10}{10^2+\omega^2}"],
    "Fourier Gaussian": [
        r"\sqrt{\frac{\pi}{19}}e^{-\frac{\omega^2}{4\cdot 19}}",
        r"\sqrt{\frac{\pi}{19}}e^{-\frac{\omega^2}{76}}",
    ],
}


def normalize(text):
    return re.sub(r"\s+|\\(?:left|right|,|;)", "", text).lower()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model")
    parser.add_argument("--adapter")
    parser.add_argument("--repetition-penalty", type=float, default=1.08)
    args = parser.parse_args()
    mx.set_cache_limit(24 * 1024 * 1024)
    model, tokenizer = load(args.model, adapter_path=args.adapter)
    correct = 0
    for name, question, expected in CASES:
        prompt = tokenizer.apply_chat_template(
            [{"role": "user", "content": f"{INSTRUCTIONS}\n\nQuestion: {question}"}],
            add_generation_prompt=True,
        )
        result = generate(
            model, tokenizer, prompt=prompt, max_tokens=256, prefill_step_size=128,
            sampler=make_sampler(temp=0),
            logits_processors=make_logits_processors(
                repetition_penalty=args.repetition_penalty, repetition_context_size=64
            ),
        )
        # Use the final display equation to avoid credit for correct intermediate text.
        display = re.findall(r"\$\$(.*?)\$\$", result, flags=re.DOTALL)
        final = display[-1] if display and name != "Tutor scope" else result
        passed = any(normalize(value) in normalize(final)
                     for value in [expected, *EQUIVALENTS.get(name, [])])
        correct += passed
        print(f"{name}: {'MATCH' if passed else 'REVIEW'}\n{result}\n")
    print(f"Exact-expression checks: {correct}/{len(CASES)}")
    print(f"Peak active MLX bytes: {mx.get_peak_memory()}")


if __name__ == "__main__":
    main()
