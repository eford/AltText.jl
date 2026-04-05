# src/markdown.jl — Markdown / Franklin.jl generate and apply passes.

"""
    _generate_alt_text_markdown(source; kwargs...) -> Vector{String}

Internal Markdown / Franklin.jl entry point.  Called by `generate_alt_text`
via `dispatch.jl`.

# Keyword Arguments

*Config*:
- `config_file`, `project_dir`

*Franklin*:
- `site_root::String`

*Per-call overrides*:
- `model`, `schema`, `http_kwargs`, `prompt`, `context_prompt`
- `use_context`, `context_chars`, `ollama_url`
- `foundry_url`, `foundry_api_key`, `foundry_deployment`

*Output & behaviour*:
- `out_dir::String`
- `force::Bool`   — overwrite existing TOML files (default: `false`)
- `dry_run::Bool` — list images without calling the LLM (default: `false`)

Additional kwargs forwarded to `aiscan`.
"""
function _generate_alt_text_markdown(source::String;
                                      site_root::String="",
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
    isfile(source) || error("File not found: $source")

    src_dir   = dirname(abspath(source))
    out_dir   = isempty(out_dir) ? src_dir : out_dir
    site_root = isempty(site_root) ? detect_site_root(src_dir) : site_root

    pdir = isempty(project_dir) ? site_root : project_dir
    cfg  = load_config(; project_dir=pdir, config_file)
    cfg  = merge_config(cfg; model, schema, http_kwargs, prompt,
                             context_prompt, use_context, context_chars,
                             ollama_url, foundry_url, foundry_api_key,
                             foundry_deployment)

    @info "Parsing Markdown: $source"
    md     = read(source, String)
    images = find_images(md)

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
            @info "  [$i/$n] [$(img.kind)] $(img.src)"
        end
        return String[]
    end

    written = String[]
    for (i, img) in enumerate(to_process)
        @info "Processing [$i/$n] [$(img.kind)]: $(img.src)"
        resolved, is_remote = resolve_image(img.src, source; site_root)

        context = if cfg.use_context
            ctx = extract_markdown_context(md, img.src;
                      context_chars=cfg.context_chars)
            isempty(ctx) || @info "  Extracted $(length(ctx)) chars of Markdown context"
            ctx
        else
            ""
        end

        alt = generate_alt_text_for_image(resolved, is_remote, cfg;
                  context, source_type="Markdown", kwargs...)
        isempty(alt) && continue
        path = write_toml(out_dir, img.src, img.kind, alt; force)
        push!(written, path)
    end

    @info "Done. Wrote $(length(written))/$n TOML file(s)."
    return written
end

"""
    _apply_alt_text_markdown(source; output_path, toml_dir, require_reviewed) -> String

Internal Markdown apply pass.  Called by `apply_alt_text` via `dispatch.jl`.

# Keyword Arguments
- `output_path::String`       — destination file (default: `page.alt.md`)
- `toml_dir::String`          — directory to search for `.toml` files
- `require_reviewed::Bool`    — only apply entries where `reviewed = true`
"""
function _apply_alt_text_markdown(source::String;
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

    md, applied = _apply_md_alt_text(read(source, String), toml_map)

    write(output_path, md)
    @info "Done. Applied $applied alt text(s). Output: $output_path"
    return output_path
end

# ── internal helpers ──────────────────────────────────────────────────────────

function _apply_md_alt_text(md::String,
                             toml_map::Dict{String,String})::Tuple{String,Int}
    applied = 0
    result  = md

    for (src, alt) in toml_map
        esc = _regex_escape(src)

        pat = Regex("!\\[\\s*\\]\\(" * esc * raw"(\s+\"[^\"]*\")?\)")
        if occursin(pat, result)
            result  = replace(result, pat => "![$(alt)]($(src))")
            applied += 1
            @info "  [markdown] Applied alt to: $src"
            continue
        end

        pat = Regex(raw"\\fig\{" * esc * raw"\}")
        if occursin(pat, result)
            result  = replace(result, pat => "\\figalt{$(alt)}{$(src)}")
            applied += 1
            @info "  [\\fig] Applied alt to: $src"
            continue
        end

        pat = Regex(raw"\\figalt\{\s*\}\{" * esc * raw"\}")
        if occursin(pat, result)
            result  = replace(result, pat => "\\figalt{$(alt)}{$(src)}")
            applied += 1
            @info "  [\\figalt] Applied alt to: $src"
            continue
        end
    end

    return result, applied
end
