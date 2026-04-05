# src/config.jl

import PromptingTools as PT

# ── built-in prompt templates ─────────────────────────────────────────────────
# (unchanged — same PROMPT_TEMPLATES dict as before)

const PROMPT_TEMPLATES = Dict{Symbol,String}(

    :default => """
You are an accessibility expert writing alt text for images on a website.
Describe this image concisely in 1–2 sentences (ideally ≤125 characters).
Focus on meaningful content; omit phrases like "image of" or "picture of".
Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :concise => """
You are an accessibility expert.
Describe this image in one short sentence of ≤80 characters.
Be specific but brief. Omit "image of" / "photo of".
Return ONLY the alt text — no quotes, no extra text.
""",

    :detailed => """
You are a senior accessibility specialist preparing alt text for a
professional website.  Examine the image carefully and write a thorough
description (2–3 sentences, up to 250 characters) that conveys:
  • The primary subject and its context
  • Any text, numbers, or labels visible in the image
  • Colours or visual style only when they carry meaning
  • The mood or setting if relevant to understanding the content
Omit decorative details and filler phrases like "image of".
Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :scientific => """
You are an accessibility expert specialising in scientific and technical
content.  This image is from a research or technical website.
Write alt text (2–3 sentences, up to 300 characters) that describes:
  • The type of figure (e.g. bar chart, scatter plot, diagram, microscopy image)
  • The key variables, axes, or components labelled in the figure
  • The main finding, trend, or relationship shown
  • Units and scale where visible and meaningful
Do not speculate beyond what is visible.
Omit filler phrases like "image of" or "this is a graph of".
Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :ecommerce => """
You are an accessibility expert writing alt text for product images on an
e-commerce website.
Write a concise description (1–2 sentences, ≤150 characters) that includes:
  • The product name or type
  • Key visual attributes (colour, material, shape) that help identify it
  • Any text or branding visible on the product
Omit phrases like "image of" or "photo of".
Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :seo => """
You are an accessibility and SEO expert writing alt text for a marketing
website.  Write a natural, descriptive sentence (≤125 characters) that:
  • Accurately describes the image content
  • Incorporates relevant descriptive keywords naturally
  • Reads fluently — not a keyword list
  • Omits "image of", "photo of", and similar filler
Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :context_default => """
You are an accessibility expert writing alt text for images on a website.
Describe this image concisely in 1–2 sentences (ideally ≤125 characters).
Focus on meaningful content; omit phrases like "image of" or "picture of".
Return ONLY the alt text string — no quotes, no extra commentary.

The following {{source_type}} surrounds this image on the page.
Use it to inform your description where relevant, but describe what you
actually see in the image — do not invent details not visible in it.

<context>
{{context}}
</context>
""",

    :context_detailed => """
You are a senior accessibility specialist preparing alt text for a
professional website.  Write a thorough description (2–3 sentences,
up to 250 characters) covering the primary subject, any visible text or
labels, and relevant visual context.

The following {{source_type}} surrounds this image on the page.
Use it to understand the image's purpose and audience, but base your
description only on what is actually visible in the image.

<context>
{{context}}
</context>

Return ONLY the alt text string — no quotes, no extra commentary.
""",

    :context_scientific => """
You are an accessibility expert specialising in scientific and technical
content.  Write alt text (2–3 sentences, up to 300 characters) describing:
  • The figure type (chart, plot, diagram, etc.)
  • Key variables, axes, or components
  • The main finding or trend
  • Units and scale where visible

The following {{source_type}} from the paper or article surrounds this figure.
Use it to identify variable names, units, and the scientific context, but
describe only what is visible in the image itself.

<context>
{{context}}
</context>

Return ONLY the alt text string — no quotes, no extra commentary.
""",
)

const DEFAULT_PROMPT         = PROMPT_TEMPLATES[:default]
const DEFAULT_CONTEXT_PROMPT = PROMPT_TEMPLATES[:context_default]

# ── config struct ─────────────────────────────────────────────────────────────

struct AltTextConfig
    model::String
    schema
    http_kwargs::NamedTuple
    prompt::String
    context_prompt::String
    use_context::Bool
    context_chars::Int
    ollama_url::String
    foundry_url::String
    foundry_api_key::String
    foundry_deployment::String
end

# ── file paths ────────────────────────────────────────────────────────────────

function user_config_path()::String
    base = if Sys.iswindows()
        get(ENV, "APPDATA", homedir())
    else
        get(ENV, "XDG_CONFIG_HOME", joinpath(homedir(), ".config"))
    end
    return joinpath(base, "alt_text_generator", "config.toml")
end

function project_config_path(dir::String)::String
    joinpath(dir, "alt_text_config.toml")
end

const DEFAULT_CONFIG = (
    model              = "gpt4o",
    schema             = nothing,
    http_kwargs        = (;),
    prompt             = DEFAULT_PROMPT,
    context_prompt     = DEFAULT_CONTEXT_PROMPT,
    use_context        = false,
    context_chars      = 500,
    ollama_url         = "http://localhost:11434",
    foundry_url        = "",
    foundry_api_key    = "",
    foundry_deployment = "",
)

# ── TOML parsing helpers ──────────────────────────────────────────────────────

function _parse_schema(name;
                       ollama_url::String         = DEFAULT_CONFIG.ollama_url,
                       foundry_url::String        = "",
                       foundry_api_key::String    = "",
                       foundry_deployment::String = "")
    (name === nothing || name == "") && return nothing

    using_foundry = !isempty(foundry_url)

    if name == "openai"
        using_foundry && return _make_foundry_schema(:openai,
                                    foundry_url, foundry_api_key, foundry_deployment)
        return PT.OpenAISchema()

    elseif name == "anthropic"
        using_foundry && return _make_foundry_schema(:anthropic,
                                    foundry_url, foundry_api_key, foundry_deployment)
        return PT.AnthropicSchema()

    elseif name == "ollama"
        return _make_ollama_schema(ollama_url)

    else
        throw(ArgumentError(
            "Unknown schema \"$name\". Valid values: openai, anthropic, ollama"))
    end
end

function _make_ollama_schema(url::String)
    ENV["OLLAMA_API_URL"] = url
    return PT.OllamaSchema()
end

struct FoundryConfig
    base_schema
    api_url::String
    api_key::String
    deployment::String
end

function _make_foundry_schema(kind::Symbol,
                               url::String,
                               api_key::String,
                               deployment::String)::FoundryConfig
    key = if !isempty(api_key)
        api_key
    elseif haskey(ENV, "FOUNDRY_API_KEY")
        ENV["FOUNDRY_API_KEY"]
    else
        @warn "No Foundry API key found.  Set FOUNDRY_API_KEY or pass foundry_api_key=."
        ""
    end

    base = kind == :openai ? PT.OpenAISchema() : PT.AnthropicSchema()
    return FoundryConfig(base, rstrip(url, '/'), key, deployment)
end

is_foundry(::FoundryConfig) = true
is_foundry(_)               = false

function _parse_http_kwargs(d)::NamedTuple
    (d isa Dict) || return (;)
    isempty(d) && return (;)
    return NamedTuple([Symbol(k) => v for (k, v) in d])
end

function _load_toml(path::String)::Dict{String,Any}
    isfile(path) || return Dict{String,Any}()
    @info "Loading config: $path"
    return TOML.parsefile(path)
end

"""
    _get(d, keys...) -> value or nothing

Safe nested dictionary lookup.  Returns `nothing` if any intermediate key
is missing or if an intermediate value is not a `Dict`.
"""
function _get(d, keys...)
    current = d
    for k in keys[1:end-1]
        current = get(current, k, nothing)
        (current isa Dict) || return nothing
    end
    return get(current, keys[end], nothing)
end

# ── prompt preset resolution ──────────────────────────────────────────────────

function resolve_prompt(preset_or_template::String, is_context::Bool=false)::String
    isempty(preset_or_template) && return is_context ? DEFAULT_CONTEXT_PROMPT : DEFAULT_PROMPT

    key = Symbol(lowercase(strip(preset_or_template)))

    # Auto-select context variant first when is_context (e.g. "scientific" → :context_scientific)
    if is_context
        ctx_key = Symbol("context_" * string(key))
        haskey(PROMPT_TEMPLATES, ctx_key) && return PROMPT_TEMPLATES[ctx_key]
    end

    # Direct hit (e.g. "context_scientific")
    haskey(PROMPT_TEMPLATES, key) && return PROMPT_TEMPLATES[key]

    # Treat as a literal template
    return preset_or_template
end

# ── public API ────────────────────────────────────────────────────────────────

"""
    load_config(; project_dir, config_file) -> AltTextConfig

Load and merge configuration from disk.

Priority (highest → lowest):
  1. Call-site kwargs via `merge_config`
  2. Project config  `<project_dir>/alt_text_config.toml`
  3. User config     `~/.config/alt_text_generator/config.toml`
  4. Built-in defaults
"""
function load_config(; project_dir::String="",
                       config_file::String="")::AltTextConfig

    user_raw    = _load_toml(user_config_path())
    project_raw = if !isempty(config_file)
        _load_toml(config_file)
    elseif !isempty(project_dir)
        _load_toml(project_config_path(project_dir))
    else
        Dict{String,Any}()
    end

    pick(default, keys...) = let pv = _get(project_raw, keys...),
                                  uv = _get(user_raw,    keys...)
        pv !== nothing ? pv : (uv !== nothing ? uv : default)
    end

    # ── Foundry ───────────────────────────────────────────────────────────────
    foundry_url        = pick("",  "llm", "foundry", "url")
    foundry_api_key    = pick("",  "llm", "foundry", "api_key")
    foundry_deployment = pick("",  "llm", "foundry", "deployment")

    # ── Schema ────────────────────────────────────────────────────────────────
    ollama_url  = pick(DEFAULT_CONFIG.ollama_url, "llm", "ollama_url")
    schema_name = pick(nothing, "llm", "schema")
    schema      = _parse_schema(schema_name;
                      ollama_url, foundry_url, foundry_api_key, foundry_deployment)

    # ── Prompts ───────────────────────────────────────────────────────────────
    # Explicit template takes priority over preset name.
    prompt_template    = pick("", "prompt", "template")
    prompt_preset_name = pick("", "prompt", "preset")
    prompt = if !isempty(prompt_template)
        strip(prompt_template)
    elseif !isempty(prompt_preset_name)
        resolve_prompt(prompt_preset_name, false)
    else
        strip(DEFAULT_PROMPT)
    end

    # Fix 8: context prompt auto-selects from the main preset when
    # [prompt.context] is omitted entirely.
    ctx_template    = pick("", "prompt", "context", "template")
    ctx_preset_name = pick("", "prompt", "context", "preset")
    context_prompt = if !isempty(ctx_template)
        strip(ctx_template)
    elseif !isempty(ctx_preset_name)
        resolve_prompt(ctx_preset_name, true)
    elseif !isempty(prompt_preset_name)
        # Auto-select the context variant of the main preset
        resolve_prompt(prompt_preset_name, true)
    else
        DEFAULT_CONTEXT_PROMPT
    end

    return AltTextConfig(
        pick(DEFAULT_CONFIG.model,         "llm", "model"),
        schema,
        _parse_http_kwargs(pick(Dict(),    "llm", "http_kwargs")),
        prompt,
        context_prompt,
        pick(DEFAULT_CONFIG.use_context,   "context", "use_context"),
        pick(DEFAULT_CONFIG.context_chars, "context", "context_chars"),
        ollama_url,
        foundry_url,
        foundry_api_key,
        foundry_deployment,
    )
end

"""
    merge_config(base::AltTextConfig; kwargs...) -> AltTextConfig

Overlay call-site keyword arguments on top of a file-loaded config.
"""
function merge_config(base::AltTextConfig;
                      model=nothing,
                      schema=nothing,
                      http_kwargs=nothing,
                      prompt=nothing,
                      context_prompt=nothing,
                      use_context=nothing,
                      context_chars=nothing,
                      ollama_url=nothing,
                      foundry_url=nothing,
                      foundry_api_key=nothing,
                      foundry_deployment=nothing,
                      kwargs...)::AltTextConfig

    resolved_ollama = ollama_url         === nothing ? base.ollama_url         : ollama_url
    resolved_furl   = foundry_url        === nothing ? base.foundry_url        : foundry_url
    resolved_fkey   = foundry_api_key    === nothing ? base.foundry_api_key    : foundry_api_key
    resolved_fdep   = foundry_deployment === nothing ? base.foundry_deployment : foundry_deployment

    if resolved_ollama != base.ollama_url
        ENV["OLLAMA_API_URL"] = resolved_ollama
    end

    # Fix 7: correctly infer schema name for Foundry+Anthropic
    resolved_schema = if schema !== nothing
        schema
    elseif resolved_furl   != base.foundry_url        ||
           resolved_fkey   != base.foundry_api_key    ||
           resolved_fdep   != base.foundry_deployment ||
           resolved_ollama != base.ollama_url
        schema_name = if is_foundry(base.schema)
            # Inspect the *inner* schema to determine the correct backend
            base.schema.base_schema isa PT.AnthropicSchema ? "anthropic" : "openai"
        elseif base.schema isa PT.OpenAISchema
            "openai"
        elseif base.schema isa PT.AnthropicSchema
            "anthropic"
        elseif base.schema isa PT.OllamaSchema
            "ollama"
        else
            nothing
        end
        _parse_schema(schema_name;
            ollama_url         = resolved_ollama,
            foundry_url        = resolved_furl,
            foundry_api_key    = resolved_fkey,
            foundry_deployment = resolved_fdep)
    else
        base.schema
    end

    resolved_prompt = if prompt === nothing
        base.prompt
    else
        resolve_prompt(string(prompt), false)
    end

    resolved_ctx_prompt = if context_prompt === nothing
        base.context_prompt
    else
        resolve_prompt(string(context_prompt), true)
    end

    AltTextConfig(
        model          === nothing ? base.model          : model,
        resolved_schema,
        http_kwargs    === nothing ? base.http_kwargs    : http_kwargs,
        resolved_prompt,
        resolved_ctx_prompt,
        use_context    === nothing ? base.use_context    : use_context,
        context_chars  === nothing ? base.context_chars  : context_chars,
        resolved_ollama,
        resolved_furl,
        resolved_fkey,
        resolved_fdep,
    )
end

function list_prompt_presets(; verbose::Bool=false)
    println("Available prompt presets:")
    println()
    for (name, template) in sort(collect(PROMPT_TEMPLATES); by=x->string(x[1]))
        println("  :$(name)")
        if verbose
            println()
            for line in split(strip(template), '\n')
                println("    ", line)
            end
            println()
        end
    end
    println()
    println("Usage in config file:  prompt.preset = \"scientific\"")
    println("Usage in Julia:        merge_config(cfg; prompt = \"scientific\")")
end

function write_default_config(path::String=project_config_path(pwd()))
    isfile(path) && error("Config file already exists: $path  (delete it first)")
    open(path, "w") do io
        print(io, """
# AltTextGenerator configuration
# --------------------------------
# All keys are optional; omit any section to use the built-in default.
# Priority: call-site kwargs > this file > user config > built-in defaults.

[llm]
model = "$(DEFAULT_CONFIG.model)"
# schema = "openai"
ollama_url = "$(DEFAULT_CONFIG.ollama_url)"

[llm.http_kwargs]
# timeout = 60

[llm.foundry]
# url        = "https://my-project.api.azureml.ms"
# api_key    = ""
# deployment = "gpt-4o"

[prompt]
preset = "default"
# template = "..."   # overrides preset

[prompt.context]
# preset = "context_scientific"

[context]
use_context   = $(DEFAULT_CONFIG.use_context)
context_chars = $(DEFAULT_CONFIG.context_chars)
""")
    end
    @info "Written example config: $path"
    return path
end
