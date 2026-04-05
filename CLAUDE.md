# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Package Purpose

**AltTextGenerator.jl** automatically generates accessibility alt text for images in HTML and Franklin.jl Markdown files using vision LLMs (e.g., GPT-4o) via PromptingTools.jl. It implements a two-pass workflow: generate TOML sidecar files → human review → apply alt text to source files.

## Commands

Run all tests:
```bash
julia --project=. -e 'using Pkg; Pkg.test()'
```

Run a single test file from the Julia REPL:
```julia
using Pkg; Pkg.activate(".")
include("test/runtests.jl")
# or a specific file:
include("test/test_image_finding.jl")
```

Build documentation:
```bash
julia --project=docs docs/make.jl
```

## Architecture

### Two-Pass Workflow
1. `generate_alt_text(file)` — finds images missing alt text, calls vision LLM, writes `.toml` sidecar files
2. Human reviews and edits TOML sidecars (sets `reviewed = true`)
3. `apply_alt_text(file)` — reads reviewed TOML sidecars and rewrites the source file with alt text injected

### Module Responsibilities

- **`dispatch.jl`** — top-level entry point; routes to HTML or Markdown handlers based on file extension; exists to avoid Julia method overwrite conflicts
- **`image_finding.jl`** — detects images in HTML (`<img>`) and Markdown (`![]()`, Franklin `\fig{}`, `\figalt{}{}`) returning `FoundImage` structs
- **`image_resolution.jl`** — resolves image src paths to local files or remote URLs; auto-detects Franklin `_assets/` conventions and `__site/` built output
- **`config.jl`** — two-tier config (user `~/.config/alt_text_generator/config.toml` + project `alt_text_generator.toml`); defines 6 prompt templates (default, concise, detailed, scientific, ecommerce, seo) and `FoundryConfig` for MS AI Foundry
- **`llm.jl`** — wraps `PromptingTools.aiscan` for vision LLM calls; handles context-aware prompting and multi-backend support (OpenAI, Anthropic, Ollama, Foundry)
- **`toml_io.jl`** — reads/writes TOML sidecars; appends hash suffix to filenames on collision; preserves existing sidecars unless `force=true`
- **`context_extraction.jl`** — extracts surrounding HTML/Markdown text around images to improve LLM prompt quality
- **`html.jl`** / **`markdown.jl`** — format-specific generation and application passes

### TOML Sidecar Format
```toml
filename = "hero.png"
src      = "/assets/img/hero.png"
kind     = "markdown"    # html | markdown | fig | figalt
alt_text = "Generated description"
reviewed = false         # human sets to true after review
notes    = ""
```

### LLM Tests
Tests in `test/test_llm.jl` and `test/test_foundary.jl` are skipped when `OPENAI_API_KEY` is not set — this is intentional for CI.

### Legacy Code
The `pass1/` directory is an archive of the earlier implementation and should not be modified.
