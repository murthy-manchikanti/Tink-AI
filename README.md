# Tink AI

Tink is an offline math and physics tutor for Apple silicon Macs. It shows worked solutions and renders LaTeX directly in the chat.

## Run locally

1. Use macOS 15.7 or later, Xcode with its Metal Toolchain component, and Git LFS.
2. Run `git lfs pull --include='TutorModel/**' --exclude=''` from the repository root to fetch the active model and tokenizer.
3. Open `Tink AI.xcodeproj`, select the **Tink AI** scheme, and click Run.

Send a question with **⌘ Return**. Use **Stop** to cancel generation and keep the partial answer. The composer accepts text files, PDFs with selectable text, and images with readable text. Attach a short excerpt if a file exceeds the local tutor's input limit.

## Model, battery, and memory

Tink bundles a 151 MB, 4-bit Gemma 3 270M checkpoint fine-tuned on math and physics tutoring, including Laplace and Fourier transforms and first-order differential equations. The earlier model is excluded from the app bundle.

Supported projectile, vertical launch, monomial derivative, and sine or cosine Laplace calculations run directly without loading the model. For other questions, Tink loads the model on demand, limits input and output, and releases the model and clears MLX's allocation cache after 60 idle seconds. macOS Low Power Mode shortens that interval to 10 seconds and lowers the response limit from 256 to 160 tokens.

Generated solutions can contain errors. See the [training and evaluation notes](training/README.md) for the recipe and tested examples and the [Gemma terms](TutorModel/Gemma-Terms.txt) for the bundled model.
