#!/usr/bin/env julia
# bin/generate_alt_text
#
# CLI wrapper for AltTextGenerator.generate_alt_text.
#
# Usage (HTML):
#   generate_alt_text path/to/page.html [--out-dir DIR] [--model gpt4o]
#
# Usage (Markdown / Franklin):
#   generate_alt_text path/to/page.md [--site-root DIR] [--out-dir DIR] [--model gpt4o]

using AltTextGenerator

function parse_args(args)
    opts = Dict{String,String}(
        "out-dir"   => "",
        "site-root" => "",
        "model"     => "gpt4o",
    )
    positional = String[]
    i = 1
    while i <= length(args)
        a = args[i]
        if startswith(a, "--")
            key = lstrip(a, '-')
            i  += 1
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

source, opts = parse_args(ARGS)

if endswith(source, ".md")
    generate_alt_text(source;
        site_root = opts["site-root"],
        out_dir   = opts["out-dir"],
        model     = opts["model"])
else
    generate_alt_text(source;
        out_dir = opts["out-dir"],
        model   = opts["model"])
end

