# src/html.jl — HTML-specific generate and apply passes.

"""
    _generate_alt_text_html(source; kwargs...) -> Vector{String}

Internal HTML entry point.  Called by `generate_alt_text` via `dispatch.jl`.

# Keyword Arguments

*Config*:
- `config_file`, `project_dir`

*Per-call overrides*:
- `model`, `schema`, `http_kwargs`, `prompt`, `context_prompt`
- `use_context`, `context_chars`, `ollama_url`
- `foundry_url`, `foundry_api_key`, `foundry_deployment`

*Output & behaviour*:
- `out_dir::String`        — directory for TOML files
- `force::Bool`            — overwrite existing TOML files (default: `false`)
- `dry_run::Bool`          — list images without calling the LLM (default: `false`)

Additional kwargs forwarded to `aiscan`.
"""
function _generate_alt_text_html(source::String;
                                  out_dir::String="",
                                  config_file::String="",
                                  project_dir::String="",
                                  force::Bool=false,
                                  dry_run::Bool=false,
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
                                  kwargs...)::Vector{String}
    is_url  = startswith(source, "http://") || startswith(source, "https://")
    src_dir = is_url ? pwd() : dirname(abspath(source))
    out_dir = isempty(out_dir) ? src_dir : out_dir

    pdir = isempty(project_dir) ? src_dir : project_dir
    cfg  = load_config(; project_dir=pdir, config_file)
    cfg  = merge_config(cfg; model, schema, http_kwargs, prompt,
                             context_prompt, use_context, context_chars,
                             ollama_url, foundry_url, foundry_api_key,
                             foundry_deployment)

    @info "Loading HTML from: $source"
    html_str = is_url ? String(HTTP.get(source).body) : read(source, String)
    doc      = parsehtml(html_str)

    images     = find_images(doc)
    to_process = filter(img -> !img.has_alt, images)

    if isempty(to_process)
        @info "No images without alt text found."
        return String[]
    end

    n = length(to_process)
    @info "Found $n image(s) without alt text."

    if dry_run
        @info "Dry run — listing images only (no LLM calls, no files written):"
        for (i, img) in enumerate(to_process)
            @info "  [$i/$n] $(img.src)"
        end
        return String[]
    end

    written = String[]
    for (i, img) in enumerate(to_process)
        @info "Processing [$i/$n]: $(img.src)"
        resolved, is_remote = resolve_image(img.src, is_url ? pwd() : source)

        context = if cfg.use_context
            ctx = extract_html_context(html_str, img.src;
                      context_chars=cfg.context_chars)
            isempty(ctx) || @info "  Extracted $(length(ctx)) chars of HTML context"
            ctx
        else
            ""
        end

        alt = generate_alt_text_for_image(resolved, is_remote, cfg;
                  context, source_type="HTML", kwargs...)
        isempty(alt) && continue
        path = write_toml(out_dir, img.src, img.kind, alt; force)
        push!(written, path)
    end

    @info "Done. Wrote $(length(written))/$n TOML file(s)."
    return written
end

"""
    _apply_alt_text_html(source; output_path, toml_dir, require_reviewed) -> String

Internal HTML apply pass.  Called by `apply_alt_text` via `dispatch.jl`.

# Keyword Arguments
- `output_path::String`       — destination file (default: `page.alt.html`)
- `toml_dir::String`          — directory to search for `.toml` files
- `require_reviewed::Bool`    — only apply entries where `reviewed = true`
"""
function _apply_alt_text_html(source::String;
                               output_path::String="",
                               toml_dir::String="",
                               require_reviewed::Bool=false)::String
    isfile(source) || error("File not found: $source")

    toml_dir    = isempty(toml_dir) ? dirname(abspath(source)) : toml_dir
    output_path = isempty(output_path) ?
        splitext(source)[1] * ".alt" * splitext(source)[2] : output_path

    toml_map = load_toml_map(toml_dir; require_reviewed)
    isempty(toml_map) && (@warn "No applicable TOML files found in $toml_dir."; return "")

    @info "Loaded $(length(toml_map)) alt text entry/entries."

    doc     = parsehtml(read(source, String))
    applied = 0

    for node in PreOrderDFS(doc.root)
        node isa HTMLElement{:img} || continue
        a   = attrs(node)
        src = get(a, "src", "")
        isempty(src) && continue

        if haskey(toml_map, src)
            current = get(a, "alt", nothing)
            if current === nothing || isempty(strip(current))
                a["alt"] = toml_map[src]
                applied += 1
                @info "  Applied alt to: $src"
            end
        end
    end

    write(output_path, _serialize_html(doc))
    @info "Done. Applied $applied alt text(s). Output: $output_path"
    return output_path
end

# ── internal HTML serialiser ──────────────────────────────────────────────────

const _VOID_ELEMENTS = Set([
    "area","base","br","col","embed","hr","img",
    "input","link","meta","param","source","track","wbr",
])

function _serialize_node(io::IO, node::HTMLNode)
    if node isa HTMLText
        print(io, node.text)
        return
    end
    if node isa HTMLElement
        t = string(tag(node))
        print(io, "<", t)
        for (k, v) in attrs(node)
            print(io, " ", k, "=\"", replace(v, "\"" => "&quot;"), "\"")
        end
        if t in _VOID_ELEMENTS
            print(io, ">")
        else
            print(io, ">")
            for child in AbstractTrees.children(node)
                _serialize_node(io, child)
            end
            print(io, "</", t, ">")
        end
    end
end

function _serialize_html(doc::HTMLDocument)::String
    io = IOBuffer()
    isempty(doc.doctype) || println(io, "<!DOCTYPE ", doc.doctype, ">")
    _serialize_node(io, doc.root)
    return String(take!(io))
end
