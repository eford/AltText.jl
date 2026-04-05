# src/dispatch.jl
#
# Top-level dispatchers that route to the HTML or Markdown code paths
# based on file extension.  This avoids the method-overwrite bug where
# html.jl and markdown.jl both defined generate_alt_text(::String;...).

"""
    _detect_format(source) -> Symbol

Infer `:html` or `:markdown` from the file extension of `source`.
Falls back to `:html` for URLs without a recognised extension.
"""
function _detect_format(source::String)::Symbol
    ext = lowercase(splitext(source)[2])
    ext in (".md", ".markdown", ".franklin") && return :markdown
    ext in (".html", ".htm")                 && return :html
    # URLs without a file extension — assume HTML
    if startswith(source, "http://") || startswith(source, "https://")
        return :html
    end
    @warn "Cannot detect format from extension '$(ext)'; defaulting to :html. " *
          "Pass format = :html or format = :markdown to override."
    return :html
end

"""
    generate_alt_text(source; format, kwargs...) -> Vector{String}

Find all images missing alt text in `source`, generate alt text via a vision
LLM, and write one TOML sidecar file per image.

Dispatches to the HTML or Markdown code path based on file extension.
Pass `format = :html` or `format = :markdown` to override auto-detection.

Returns the list of TOML file paths written.

See `_generate_alt_text_html` and `_generate_alt_text_markdown` for the
full keyword argument documentation.
"""
function generate_alt_text(source::String;
                           format::Symbol=_detect_format(source),
                           kwargs...)::Vector{String}
    if format == :html
        return _generate_alt_text_html(source; kwargs...)
    elseif format == :markdown
        return _generate_alt_text_markdown(source; kwargs...)
    else
        error("Unknown format :$format. Use :html or :markdown.")
    end
end

"""
    apply_alt_text(source; format, kwargs...) -> String

Read TOML sidecar files and rewrite `source` with alt text injected.

Dispatches to the HTML or Markdown code path based on file extension.
Pass `format = :html` or `format = :markdown` to override auto-detection.

Returns the path of the output file.
"""
function apply_alt_text(source::String;
                        format::Symbol=_detect_format(source),
                        kwargs...)::String
    if format == :html
        return _apply_alt_text_html(source; kwargs...)
    elseif format == :markdown
        return _apply_alt_text_markdown(source; kwargs...)
    else
        error("Unknown format :$format. Use :html or :markdown.")
    end
end
