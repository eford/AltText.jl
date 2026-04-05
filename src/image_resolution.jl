# src/image_resolution.jl

"""
    resolve_image(src, source_path; site_root) -> (path, is_remote)

Resolve an image `src` attribute to a concrete file path or URL.
"""
function resolve_image(src::String, source_path::String;
                       site_root::String="")::Tuple{String,Bool}
    # Fix 2: explicit if-block avoids || / && precedence trap
    if startswith(src, "http://") || startswith(src, "https://")
        return src, true
    end
    if startswith(src, "data:")
        return src, false
    end

    source_dir = dirname(abspath(source_path))
    root       = isempty(site_root) ? detect_site_root(source_dir) : site_root

    candidates = [
        joinpath(source_dir, src),
        joinpath(root, lstrip(src, '/')),
        joinpath(root, replace(lstrip(src, '/'), "assets/" => "_assets/", count=1)),
        joinpath(root, "_assets", lstrip(src, '/')),
        joinpath(root, "__site",  lstrip(src, '/')),
    ]

    for c in candidates
        isfile(c) && return c, false
    end

    @warn "Could not resolve image locally: $src"
    return src, false
end

"""
    detect_site_root(start_dir) -> String

Walk up the directory tree from `start_dir` looking for a Franklin project root
(identified by `config.md` or an `_assets/` directory).
"""
function detect_site_root(start_dir::String)::String
    dir = start_dir
    for _ in 1:10
        if isfile(joinpath(dir, "config.md")) || isdir(joinpath(dir, "_assets"))
            return dir
        end
        parent = dirname(dir)
        parent == dir && break
        dir = parent
    end
    return start_dir
end

"""
    download_image(url) -> local_path

Download a remote image to a temporary file and return its path.
"""
function download_image(url::String)::String
    ext = let m = match(r"\.\w+$", split(url, "?")[1])
        m !== nothing ? m.match : ".jpg"
    end
    tmp = tempname() * ext
    HTTP.download(url, tmp)
    return tmp
end


