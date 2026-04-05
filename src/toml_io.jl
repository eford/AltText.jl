"""
    toml_path_for(src, out_dir) -> String

Return the canonical TOML sidecar path for an image `src`.

When a file with the same basename already exists but maps to a *different*
`src`, a short hash suffix is appended to avoid collisions (e.g. two images
at `img/a/photo.png` and `img/b/photo.png` produce `photo.png.toml` and
`photo.png.3f2a1b7c.toml`).
"""
function toml_path_for(src::String, out_dir::String)::String
    filename  = basename(split(src, "?")[1])
    base_path = joinpath(out_dir, filename * ".toml")

    # No collision possible if the file doesn't exist yet
    isfile(base_path) || return base_path

    # Check whether the existing file is for the same src
    existing = TOML.parsefile(base_path)
    if get(existing, "src", "") == src
        return base_path                # same image — reuse the path
    end

    # Different image with the same filename — disambiguate with a hash
    hash_suffix = string(hash(src); base=16)
    # Take the last 8 hex digits for brevity
    short_hash  = hash_suffix[max(1, end-7):end]
    return joinpath(out_dir, filename * "." * short_hash * ".toml")
end

"""
    write_toml(out_dir, src, kind, alt_text; force) -> String

Write a TOML sidecar file for one image.

When `force = false` (the default), existing files are skipped so that
human edits are preserved across re-runs.  When `force = true`, the
existing file is backed up to `<path>.bak` before being overwritten.

Returns the TOML file path.

# TOML schema

```toml
filename = "hero.png"
src      = "/assets/img/hero.png"
kind     = "markdown"       # html | markdown | fig | figalt
alt_text = "Generated alt text."
reviewed = false            # set to true after human review
notes    = ""               # free-form reviewer comments

"""
function write_toml(out_dir::String, src::String,
kind::Symbol, alt_text::String;
force::Bool=false)::String
path = toml_path_for(src, out_dir)

  
if isfile(path) && !force
    @info "  Skipping $(basename(path)) — already exists (use force=true to overwrite)"
    return path
end

if isfile(path) && force
    bak = path * ".bak"
    cp(path, bak; force=true)
    @info "  Backed up existing TOML to $(bak)"
end

data = Dict(
    "filename" => basename(split(src, "?")[1]),
    "src"      => src,
    "kind"     => string(kind),
    "alt_text" => alt_text,
    "reviewed" => false,
    "notes"    => "",
)
open(path, "w") do io
    TOML.print(io, data)
end
@info "  Written: $path"
return path

end
"""
load_toml_map(dir; require_reviewed) -> Dict{String,String}
Read all .toml sidecar files in dir and return a Dict mapping
src → alt_text for every entry with a non-empty alt_text.
When require_reviewed = true, only entries where reviewed = true are
included.  This lets you gate the apply pass on human sign-off.
"""
function load_toml_map(dir::String;
require_reviewed::Bool=false)::Dict{String,String}
result = Dict{String,String}()
for fname in readdir(dir; sort=true)
endswith(fname, ".toml") || continue

  
    data     = TOML.parsefile(joinpath(dir, fname))
    src      = get(data, "src",      "")
    alt_text = get(data, "alt_text", "")

    # Fix 1: explicit if-block avoids || / && precedence trap
    if isempty(src) || isempty(alt_text)
        continue
    end

    if require_reviewed && !get(data, "reviewed", false)
        @info "  Skipping $(fname) — not yet reviewed"
        continue
    end

    result[src] = alt_text
end
return result

end
