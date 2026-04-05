# AltTextGenerator.jl

Automatically generate accessibility alt text for images in **HTML** and
**Franklin.jl Markdown** files using vision LLMs via
[PromptingTools.jl](https://github.com/svilupp/PromptingTools.jl).

## Installation

```julia
using Pkg
Pkg.add(url="https://github.com/yourname/AltTextGenerator.jl")
```

## Quick Start

```julia
using AltTextGenerator

# HTML
generate_alt_text("docs/index.html")

# Franklin Markdown (site root auto-detected)
generate_alt_text("docs/index.md")

# Review / edit the generated.toml files, then apply:
apply_alt_text("docs/index.html")
apply_alt_text("docs/index.md")
```

## CLI

```bash
export OPENAI_API_KEY="sk-..."

julia -e 'using AltTextGenerator' bin/generate_alt_text page.md --model gpt4o
julia -e 'using AltTextGenerator' bin/apply_alt_text    page.md --output page.new.md
```

## TOML Sidecar Format

```toml
filename = "hero.png"
src      = "/assets/img/hero.png"
kind     = "markdown"   # html | markdown | fig | figalt
alt_text = "A Julia REPL showing a Franklin.jl live-reload workflow."
reviewed = false        # set to true after human review
notes    = ""
```

## Supported Image Syntaxes

| Syntax | Format |
|---|---|
| HTML | `<img src="…">` |
| Markdown | `![alt](src)` |
| Franklin `\fig` | `\fig{src}` |
| Franklin `\figalt` | `\figalt{alt}{src}` |

