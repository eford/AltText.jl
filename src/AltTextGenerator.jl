"""
    AltTextGenerator

Automatically generate accessibility alt text for images in HTML and
Franklin.jl Markdown files using vision LLMs via PromptingTools.jl.

# Typical workflow

    using AltTextGenerator

    # 1. Generate TOML sidecars (dispatches on file extension)
    generate_alt_text("page.html")
    generate_alt_text("page.md"; site_root="/srv/mysite")

    # 2. Human reviews / edits the.toml files

    # 3. Apply reviewed alt text
    apply_alt_text("page.html")
    apply_alt_text("page.md")
"""
module AltTextGenerator

using AbstractTrees
using Gumbo
using HTTP
import PromptingTools as PT
using PromptingTools: aiscan
using TOML

include("config.jl")
include("image_finding.jl")
include("image_resolution.jl")
include("context_extraction.jl")
include("llm.jl")
include("toml_io.jl")
include("html.jl")
include("markdown.jl")
include("dispatch.jl")         # ← new: top-level dispatchers

export AltTextConfig
export load_config
export merge_config
export write_default_config
export list_prompt_presets
export PROMPT_TEMPLATES
export FoundryConfig
export FoundImage
export find_images
export generate_alt_text
export apply_alt_text

end # module


