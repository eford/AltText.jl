# src/llm.jl

"""
    generate_alt_text_for_image(resolved, is_remote, cfg; context, source_type, kwargs...)
        -> String

Call a vision LLM via `PromptingTools.aiscan` to generate alt text for a
single image.  Returns an empty string on failure.
"""
function generate_alt_text_for_image(resolved::String,
                                     is_remote::Bool,
                                     cfg::AltTextConfig;
                                     context::String="",
                                     source_type::String="HTML",
                                     kwargs...)::String
    local_path = if is_remote
        @info "  Downloading $resolved …"
        download_image(resolved)
    else
        resolved
    end

    if !isfile(local_path)
        @warn "  Image file not found: $local_path"
        return ""
    end

    prompt = if cfg.use_context && !isempty(context)
        render_context_prompt(cfg.context_prompt, context, source_type)
    else
        cfg.prompt
    end

    try
        msg = _call_aiscan(cfg, prompt, local_path; kwargs...)
        return strip(msg.content)
    catch e
        @warn "  LLM call failed for $local_path" exception=e
        return ""
    end
end

function _call_aiscan(cfg::AltTextConfig, prompt::String,
                      image_path::String; kwargs...)
    if cfg.schema === nothing
        return aiscan(prompt;
            image_path  = image_path,
            model       = cfg.model,
            http_kwargs = cfg.http_kwargs,
            kwargs...)

    elseif is_foundry(cfg.schema)
        return _call_aiscan_foundry(cfg, prompt, image_path; kwargs...)

    else
        return aiscan(cfg.schema, prompt;
            image_path  = image_path,
            model       = cfg.model,
            http_kwargs = cfg.http_kwargs,
            kwargs...)
    end
end

function _call_aiscan_foundry(cfg::AltTextConfig, prompt::String,
                               image_path::String; kwargs...)
    fc = cfg.schema

    api_key = if !isempty(fc.api_key)
        fc.api_key
    elseif haskey(ENV, "FOUNDRY_API_KEY")
        ENV["FOUNDRY_API_KEY"]
    else
        error("Foundry API key not found.  Set FOUNDRY_API_KEY or foundry_api_key=.")
    end

    deployment = isempty(fc.deployment) ? cfg.model : fc.deployment

    api_url = if occursin(deployment, fc.api_url)
        fc.api_url
    else
        "$(fc.api_url)/openai/deployments/$(deployment)"
    end

    @info "  Routing via MS AI Foundry: $api_url"

    return aiscan(fc.base_schema, prompt;
        image_path  = image_path,
        model       = deployment,
        api_url     = api_url,
        api_key     = api_key,
        http_kwargs = cfg.http_kwargs,
        kwargs...)
end
