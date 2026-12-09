# Tink tutor fine-tuning

Tink uses Gemma 3 270M Instruct, initialized from the [4-bit MLX conversion](https://huggingface.co/mlx-community/gemma-3-270m-it-4bit/tree/ff1143e3a10547c9f2129e94ca37059b096b23f4). The model and modified weights are subject to the [bundled Gemma terms](../TutorModel/Gemma-Terms.txt).

The bundled checkpoint was trained using MLX 0.29.3 and MLX LM 0.29.1. The generator creates 515 synthetic training examples and 72 validation examples covering projectile motion, vertical motion, Newton's second law, basic derivatives and integrals, and declining unrelated requests. The exact 20 m/s, 30° projectile prompt was held out. Some validation templates and question instances overlap with training, so validation loss does not measure general tutor accuracy.

From the repository root, after downloading the pinned base checkpoint to a local directory called `gemma-base`:

```sh
python3 training/make_data.py tutor-data
python3 -m mlx_lm lora --model gemma-base --train --data tutor-data \
  --adapter-path tutor-adapter --num-layers 8 --iters 340 --batch-size 2 \
  --learning-rate 0.0002 --steps-per-report 20 --steps-per-eval 100 \
  --val-batches 10 --save-every 100 --max-seq-length 384 --mask-prompt --seed 23
python3 -m mlx_lm fuse --model gemma-base --adapter-path tutor-adapter --save-path tutor-fused
```

The app loads the fused weights and tokenizer files from `TutorModel` using Git LFS for large files. The prior model remains in the source checkout and is excluded from the app bundle. The fine-tuned model followed the worked-answer format and declined an unrelated request in spot checks, while held-out questions still exposed numerical errors. The app calculates answers directly for supported projectile-range, vertical-launch, and monomial-derivative prompts. Other problems use generated responses.

## Advanced-math continuation

The advanced dataset covers elementary Laplace and inverse Laplace transforms, first-order homogeneous differential equations, and Fourier transforms of decaying exponentials and Gaussians. It mixes in earlier tutoring examples to preserve basic practice and domain refusals. The exact-expression evaluation is a small regression check, with held-out coefficients and known equivalent answer forms.

Use the fused checkpoint from the earlier recipe as `tutor-fused`:

```sh
python3 training/make_advanced_data.py advanced-data --keep-exact
python3 -m mlx_lm lora --model tutor-fused --train --data advanced-data \
  --adapter-path advanced-adapter --num-layers 12 --iters 260 --batch-size 2 \
  --learning-rate 0.00015 --steps-per-report 20 --steps-per-eval 65 \
  --val-batches 12 --save-every 65 --max-seq-length 384 --mask-prompt --seed 81
mkdir -p advanced-selected
cp advanced-adapter/adapter_config.json advanced-selected/
cp advanced-adapter/0000195_adapters.safetensors advanced-selected/adapters.safetensors
python3 -m mlx_lm fuse --model tutor-fused --adapter-path advanced-selected --save-path advanced-fused
python3 training/evaluate_advanced.py advanced-fused
```

The 195-step checkpoint had the lowest sampled validation loss. The evaluation measures final expression matches and one refusal example. It does not establish general advanced-math accuracy.

The bundled advanced checkpoint matched 6 of 7 math answers plus the unrelated-request refusal, compared with 0 of 7 math answers plus the refusal for the preceding checkpoint. It missed the numerator in the Laplace transform of $\sin(4t)$. The fused weights remained 150,939,130 bytes, and both checkpoints peaked at 176,088,300 bytes of active MLX allocations in the Python evaluation on this Mac. These measurements describe the small benchmark and exclude system-wide memory pressure.
