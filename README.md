# Tink AI

Tink is an offline math and physics tutor for Apple silicon Macs. It shows worked solutions and renders LaTeX directly in the chat.

## Run locally

1. Use macOS 15.7 or later, Xcode with its Metal Toolchain component, and Git LFS.
2. Run `git lfs pull --include='TutorModel/**' --exclude=''` from the repository root to fetch the active model and tokenizer.
3. Open `Tink AI.xcodeproj`, select the **Tink AI** scheme, and click Run.

Send a question with **⌘ Return**. Use **Stop** to cancel generation and keep the partial answer. The composer accepts text files, PDFs with selectable text, and images with readable text. Attach a short excerpt if a file exceeds the local tutor's input limit.

## Follow-up questions

Each open chat keeps its own active problem and up to three short exchanges for Gemma. Try “Find force for 4 kg and 3 m/s²” followed by “What if the mass is 5 kg?” The solver updates supported quantities by unit. Include units and specify which quantity changed, especially when multiple objects are involved. Gemma can use recent chat for more general follow-ups. If the prompt exceeds the token budget, Tink retries without history. New chats start empty and context stays in memory only.

## Model, battery, and memory

Tink bundles a 151 MB, 4-bit Gemma 3 270M checkpoint fine-tuned on math and physics tutoring, including Laplace and Fourier transforms and first-order differential equations. The earlier model is excluded from the app bundle.

Turn on **Solver only** in the chat header to release the loaded model and clear the MLX cache. This setting persists across launches. Unsupported questions get a short explanation. Attachments require the model.

In either mode, supported typed questions run directly without loading Gemma. The solver recognizes specific formats for arithmetic, percentages, linear and quadratic equations, polynomial calculus, trigonometric products, bracketed polynomial roots, selected transforms and first-order equations, and common SI physics formulas. Try these examples.

- \`What is 15% of 80?\`
- \`Solve x²+4x+4=0\`
- \`Differentiate x² sin(x) using the product rule.\`
- \`Find a root of x^3-2 on [1,2]\`
- \`Fourier transform of e^{-2|t|}\`
- \`Find current given 6 ohms and 12 V\`

With **Solver only** off, for other questions, Tink loads the model on demand, limits input and output, and releases the model and clears MLX's allocation cache after 60 idle seconds. macOS Low Power Mode shortens that interval to 10 seconds and lowers the response limit from 256 to 160 tokens.

Generated solutions can contain errors. See the [training and evaluation notes](training/README.md) for the recipe and tested examples and the [Gemma terms](TutorModel/Gemma-Terms.txt) for the bundled model.

## Check the standalone solver

Run from the repository root in zsh or bash.

\`\`\`sh
swiftc -O -enable-bare-slash-regex 'Tink AI/'{ChatContext,AdvancedMath,PhysicsSolver,SchoolMath,TutorCalculations}.swift Tests/SchoolMathChecks.swift -o /tmp/tink-school-check
/usr/bin/time -l /tmp/tink-school-check
\`\`\`

This measures the test process only. It excludes SwiftUI, document processing and model inference.
