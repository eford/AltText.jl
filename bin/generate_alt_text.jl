#!/usr/bin/env julia
# bin/generate_alt_text
#
# Usage:
#   generate_alt_text <file.html|file.md> [options]
#
# Options:
#   --config      PATH   explicit config TOML file
#   --project-dir DIR    search this directory for alt_text_config.toml
#   --out-dir     DIR    TOML output directory
#   --site-root   DIR    Franklin site root (Markdown only)
#
# Per-call overrides (take priority over the config file):
#   --model       MODEL  e.g. gpt4o, claude-3-5-sonnet-20241022, llava
#   --schema      NAME   openai | anthropic | ollama
#   --http-timeout SECS
#   --http-proxy  URL
#   --prompt      TEXT   inline prompt string (use config file for multi-line)

using AltTextGenerator
import PromptingTools as PT

function parse_args(args)
    opts = Dict{String,String}(
        "config"       => "",
        "project-dir"  => "",
        "out-dir"      => "",
        "site-root"    => "",
        "model"        => "",
        "schema"       => "",
        "http-timeout" => "",
        "http-proxy"   => "",
        "prompt"       => "",
    )
    positional = String[]
    i = 1
    while i <= length(args)
        a = args[i]
        if startswith(a, "--")
            key = lstrip(a, '-')
            haskey(opts, key) || error("Unknown option: $a")
            i += 1
            i > length(args) && error("Missing value for $a")
            opts[key] = args[i]
        else
            push!(positional, a)
        end
        i += 1
    end
    isempty(positional) && error("Usage: generate_alt_text <file> [options]")
    return positional[1], opts
end

function build_schema(name::String)
    isempty(name)       && return nothing
    name == "openai"    && return PT.OpenAISchema()
    name == "anthropic" && return PT.AnthropicSchema()
    name == "ollama"    && return PT.OllamaSchema()
    error("Unknown schema: $name")
end

function build_http_kwargs(opts::Dict)
    kws = Pair{Symbol,Any}[]
    isempty(opts["http-timeout"]) || push!(kws, :timeout => parse(Int, opts["http-timeout"]))
    isempty(opts["http-proxy"])   || push!(kws, :proxy   => opts["http-proxy"])
    isempty(kws) && return nothing   # nothing → merge_config keeps the config-file value
    return NamedTuple(kws)
end

source, opts = parse_args(ARGS)

# Build per-call overrides; pass nothing for anything not supplied so that
# merge_config correctly falls back to the config-file value.
schema      = build_schema(opts["schema"])
http_kwargs = build_http_kwargs(opts)
model       = isempty(opts["model"])  ? nothing : opts["model"]
prompt      = isempty(opts["prompt"]) ? nothing : opts["prompt"]

shared = (;
    config_file  = opts["config"],
    project_dir  = opts["project-dir"],
    out_dir      = opts["out-dir"],
    model,
    schema,
    http_kwargs,
    prompt,
)

if endswith(source, ".md")
    generate_alt_text(source; shared..., site_root = opts["site-root"])
else
    generate_alt_text(source; shared...)
end

