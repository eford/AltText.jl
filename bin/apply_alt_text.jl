#!/usr/bin/env julia
# bin/apply_alt_text
#
# Usage:
#   apply_alt_text <file.html|file.md> [options]
#
# Options:
#   --output            PATH   destination file (default: page.alt.html/.md)
#   --toml-dir          DIR    directory to search for.toml files
#   --format            FMT    html | markdown (auto-detected from extension)
#   --require-reviewed         only apply entries where reviewed = true

using AltTextGenerator

function parse_args(args)
    opts = Dict{String,Any}(
        "output"           => "",
        "toml-dir"         => "",
        "format"           => "",
        "require-reviewed" => false,
    )
    bool_flags = Set(["require-reviewed"])

    positional = String[]
    i = 1
    while i <= length(args)
        a = args[i]
        if startswith(a, "--")
            key = lstrip(a, '-')
            if key in bool_flags
                opts[key] = true
            else
                haskey(opts, key) || error("Unknown option: $a")
                i += 1
                i > length(args) && error("Missing value for $a")
                opts[key] = args[i]
            end
        else
            push!(positional, a)
        end
        i += 1
    end
    isempty(positional) && error("Usage: apply_alt_text <file> [options]")
    return positional[1], opts
end

source, opts = parse_args(ARGS)

format_sym = if !isempty(opts["format"])
    Symbol(lowercase(opts["format"]))
else
    AltTextGenerator._detect_format(source)
end

apply_alt_text(source;
    format           = format_sym,
    output_path      = opts["output"],
    toml_dir         = opts["toml-dir"],
    require_reviewed = opts["require-reviewed"],
)

