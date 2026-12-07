# mdtopdf

Convert Markdown documents to PDF using Quarto's Typst backend. A Swift preprocessor adds spacing around headings, lists and display math, converts common Obsidian callouts, and rewrites wikilinks and image embeds.

## Requirements

- Bash
- [Quarto](https://quarto.org/docs/get-started/) (1.4 or later, with Typst support)
- Swift compiler (`swiftc`); on macOS, install the Xcode Command Line Tools if needed (`xcode-select --install`).

## Installation

Clone this repository and compile the helper next to the wrapper:

```sh
git clone https://github.com/kevinsullivan0/kevin-utils.git
cd kevin-utils/mdtopdf
swiftc -O mdtopdf_preprocess.swift -o mdtopdf_preprocess
```

Run `./mdtopdf` from that directory, or install both executables together in a directory on your `PATH`:

```sh
mkdir -p "$HOME/.local/bin"
install -m 755 mdtopdf mdtopdf_preprocess "$HOME/.local/bin/"
```

If necessary, add `$HOME/.local/bin` to your shell's `PATH`.

## Usage

```sh
mdtopdf notes.md                  # produces notes.pdf alongside notes.md
mdtopdf -o handout.pdf notes.md   # specify an output file
mdtopdf --help
```

The source Markdown is left unchanged. Relative assets are resolved from the input document's directory. Output directories must already exist; an existing destination PDF will be replaced.

Supported Obsidian syntax includes `> [!NOTE]` callouts, `[[Note Name]]` links (rewritten to PDF paths), and `![[image.png|300]]` image embeds. This is a lightweight preprocessor, not a full Obsidian vault resolver: use paths relative to the document for embedded assets. PDF hyperlink support depends on the renderer.

The wrapper has been used on macOS. Other platforms with Bash, Swift and Quarto may work but have not been tested. Only render trusted Markdown, since Quarto can execute code cells depending on document configuration.

## Agent skill

The optional [markdown-to-pdf skill](https://github.com/kevinsullivan0/custom-agent-skills/tree/main/skills/markdown-to-pdf) describes how to use this command from an agent workflow.
