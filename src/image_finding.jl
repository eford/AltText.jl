# Structs and parsers for locating image references in HTML and Markdown.

"""
    FoundImage

Represents a single image reference found in a source file.

# Fields
- `src::String`        — the raw `src` / path as written in the source
- `kind::Symbol`       — `:html`, `:markdown`, `:fig`, or `:figalt`
- `has_alt::Bool`      — `true` if a non-empty alt attribute already exists
- `match_str::String`  — the full matched substring (used for Markdown replacement)
"""
struct FoundImage
    src::String
    kind::Symbol
    has_alt::Bool
    match_str::String
end

# ── HTML ──────────────────────────────────────────────────────────────────────

"""
    find_images(doc::HTMLDocument) -> Vector{FoundImage}

Walk a parsed Gumbo `HTMLDocument` and return every `<img>` element.
"""
function find_images(doc::HTMLDocument)::Vector{FoundImage}
    results = FoundImage[]
    for node in PreOrderDFS(doc.root)
        node isa HTMLElement{:img} || continue
        a   = attrs(node)
        src = get(a, "src", "")
        isempty(src) && continue
        startswith(src, "data:") && continue

        alt      = get(a, "alt", nothing)
        has_alt  = alt !== nothing && !isempty(strip(alt))
        push!(results, FoundImage(src, :html, has_alt, ""))
    end
    return results
end

# ── Markdown ──────────────────────────────────────────────────────────────────

"""
    find_images(md::String) -> Vector{FoundImage}

Parse a Markdown string and return every image reference, covering:
- Standard Markdown `![alt](src)`
- Franklin `\\fig{src}`
- Franklin `\\figalt{alt}{src}`
"""
function find_images(md::String)::Vector{FoundImage}
    results = FoundImage[]

    # Standard Markdown: ![alt](src) or ![alt](src "title")
    for m in eachmatch(r"!\[([^\]]*)\]\(([^)]+)\)", md)
        alt = strip(m.captures[1])
        src = strip(split(m.captures[2], r"\s+\"")[1])
        push!(results, FoundImage(src, :markdown, !isempty(alt), m.match))
    end

    # Franklin \fig{src}
    for m in eachmatch(r"\\fig\{([^}]+)\}", md)
        push!(results, FoundImage(strip(m.captures[1]), :fig, false, m.match))
    end

    # Franklin \figalt{alt}{src}
    for m in eachmatch(r"\\figalt\{([^}]*)\}\{([^}]+)\}", md)
        alt = strip(m.captures[1])
        src = strip(m.captures[2])
        push!(results, FoundImage(src, :figalt, !isempty(alt), m.match))
    end

    return results
end

