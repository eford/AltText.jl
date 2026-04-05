# src/context_extraction.jl

# ── HTML context ──────────────────────────────────────────────────────────────

"""
    extract_html_context(html_str, src; context_chars) -> String

Return up to `context_chars` characters of raw HTML immediately before and
after the first `<img>` tag whose `src` attribute matches `src`.

Returns an empty string if the tag is not found.
"""
function extract_html_context(html_str::String, src::String;
                               context_chars::Int=500)::String
    # Fix 11: handle whitespace around = and both quote styles
    src_escaped = _regex_escape(src)
    patterns = [
        Regex("src\\s*=\\s*\"" * src_escaped * "\""),
        Regex("src\\s*=\\s*'"  * src_escaped * "'"),
    ]

    idx = nothing
    for pat in patterns
        m = match(pat, html_str)
        if m !== nothing
            idx = m.offset : (m.offset + ncodeunits(m.match) - 1)
            break
        end
    end

    idx === nothing && return ""

    tag_start = _find_tag_start(html_str, first(idx))
    tag_end   = _find_tag_end(html_str,   last(idx))

    before_raw = html_str[max(1, tag_start - context_chars * 4) : prevind(html_str, tag_start)]
    after_raw  = html_str[nextind(html_str, tag_end) : min(lastindex(html_str), tag_end + context_chars * 4)]

    before = _trim_context(before_raw, context_chars, :before)
    after  = _trim_context(after_raw,  context_chars, :after)

    return strip(before * "\n[IMAGE]\n" * after)
end

"""Walk backwards from `pos` to find the opening `<` of a tag."""
function _find_tag_start(s::String, pos::Int)::Int
    i = pos
    while i > 1 && s[i] != '<'
        i = prevind(s, i)
    end
    return i
end

"""Walk forwards from `pos` to find the closing `>` of a tag."""
function _find_tag_end(s::String, pos::Int)::Int
    i = pos
    while i < lastindex(s) && s[i] != '>'
        i = nextind(s, i)
    end
    return i
end

"""
    _trim_context(s, max_chars, side) -> String

Trim a context string to at most `max_chars` *characters*, breaking at a
whitespace boundary.  `side` is `:before` (keep the tail) or `:after`
(keep the head).

Uses `collect` for correct character-level indexing on multibyte UTF-8.
"""
function _trim_context(s::String, max_chars::Int, side::Symbol)::String
    isempty(s) && return s
    chars = collect(s)
    nchars = length(chars)
    nchars <= max_chars && return s

    if side == :before
        trimmed = String(chars[nchars - max_chars + 1 : nchars])
        # Skip forward past the first partial word
        i = findfirst(isspace, trimmed)
        if i !== nothing
            rest = nextind(trimmed, i)
            rest <= lastindex(trimmed) && return trimmed[rest:end]
        end
        return trimmed
    else
        trimmed = String(chars[1:max_chars])
        # Step back to avoid a partial word at the end
        i = findlast(isspace, trimmed)
        if i !== nothing
            prev = prevind(trimmed, i)
            prev >= 1 && return trimmed[1:prev]
        end
        return trimmed
    end
end

# ── Markdown context ──────────────────────────────────────────────────────────

"""
    extract_markdown_context(md_str, src; context_chars) -> String

Return up to `context_chars` characters of Markdown immediately before and
after the first image reference whose src matches `src`.

Covers `![]()`, `\\fig{}`, and `\\figalt{}{}`.
"""
function extract_markdown_context(md_str::String, src::String;
                                   context_chars::Int=500)::String
    src_esc = _regex_escape(src)

    patterns = [
        Regex("!\\[[^\\]]*\\]\\(" * src_esc * raw"(\s+\"[^\"]*\")?\)"),
        Regex(raw"\\fig\{"        * src_esc * raw"\}"),
        Regex(raw"\\figalt\{[^}]*\}\{" * src_esc * raw"\}"),
    ]

    m = nothing
    for pat in patterns
        m = match(pat, md_str)
        m !== nothing && break
    end

    m === nothing && return ""

    # Fix 5: use ncodeunits for correct byte-level end offset
    match_start = m.offset
    match_end   = m.offset + ncodeunits(m.match) - 1

    before_start = max(1, match_start - context_chars * 4)
    after_end    = min(lastindex(md_str), match_end + context_chars * 4)

    before_raw = md_str[before_start : prevind(md_str, match_start)]
    after_raw  = md_str[nextind(md_str, match_end) : after_end]

    before = _trim_context(before_raw, context_chars, :before)
    after  = _trim_context(after_raw,  context_chars, :after)

    return strip(before * "\n[IMAGE]\n" * after)
end

# ── prompt rendering ──────────────────────────────────────────────────────────

"""
    render_context_prompt(template, context, source_type) -> String

Substitute `{{context}}` and `{{source_type}}` placeholders in `template`.
"""
function render_context_prompt(template::String,
                                context::String,
                                source_type::String)::String
    return replace(replace(template,
        "{{context}}"     => context),
        "{{source_type}}" => source_type)
end

# ── regex escaping ────────────────────────────────────────────────────────────

"""
    _regex_escape(s) -> String

Escape a string so it can be used literally inside a `Regex`.

Fix 6: uses a comprehensive set of PCRE metacharacters and escapes each
occurrence with a backslash.
"""
function _regex_escape(s::String)::String
    # All characters that have special meaning in PCRE regex
    meta = Set{Char}(raw"\.+*?()|[]{}^$-")
    return join(c in meta ? "\\" * string(c) : string(c) for c in s)
end

