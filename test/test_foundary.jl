# test/test_foundry.jl
#
# Tests for MS AI Foundry schema construction and aiscan dispatch.
# No real network calls are made.

using AltTextGenerator
using AltTextGenerator: _make_foundry_schema, _call_aiscan_foundry,
                        FoundryConfig, is_foundry, AltTextConfig,
                        DEFAULT_PROMPT, DEFAULT_CONTEXT_PROMPT, DEFAULT_CONFIG
import PromptingTools as PT
using Test

# ── helpers ───────────────────────────────────────────────────────────────────

function make_cfg(; schema=nothing,
                    foundry_url="",
                    foundry_api_key="",
                    foundry_deployment="",
                    model="gpt4o")
    AltTextConfig(
        model, schema, (;),
        DEFAULT_PROMPT, DEFAULT_CONTEXT_PROMPT,
        false, 500,
        DEFAULT_CONFIG.ollama_url,
        foundry_url, foundry_api_key, foundry_deployment,
    )
end

function make_test_image()::String
    png_bytes = UInt8[
        0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a,
        0x00,0x00,0x00,0x0d,0x49,0x48,0x44,0x52,
        0x00,0x00,0x00,0x01,0x00,0x00,0x00,0x01,
        0x08,0x02,0x00,0x00,0x00,0x90,0x77,0x53,
        0xde,0x00,0x00,0x00,0x0c,0x49,0x44,0x41,
        0x54,0x08,0xd7,0x63,0xf8,0xcf,0xc0,0x00,
        0x00,0x00,0x02,0x00,0x01,0xe2,0x21,0xbc,
        0x33,0x00,0x00,0x00,0x00,0x49,0x45,0x4e,
        0x44,0xae,0x42,0x60,0x82,
    ]
    path = tempname() * ".png"
    write(path, png_bytes)
    return path
end

# ── FoundryConfig construction ────────────────────────────────────────────────

@testset "FoundryConfig" begin

    @testset "_make_foundry_schema — openai" begin
        fc = _make_foundry_schema(:openai,
                 "https://my.api.azureml.ms", "test-key", "gpt-4o")
        @test fc isa FoundryConfig
        @test fc.base_schema isa PT.OpenAISchema
        @test fc.api_url     == "https://my.api.azureml.ms"
        @test fc.api_key     == "test-key"
        @test fc.deployment  == "gpt-4o"
    end

    @testset "_make_foundry_schema — anthropic" begin
        fc = _make_foundry_schema(:anthropic,
                 "https://my.api.azureml.ms", "test-key", "claude-3-5-sonnet")
        @test fc.base_schema isa PT.AnthropicSchema
    end

    @testset "_make_foundry_schema — falls back to FOUNDRY_API_KEY env var" begin
        withenv("FOUNDRY_API_KEY" => "env-key") do
            fc = _make_foundry_schema(:openai, "https://example.com", "", "gpt-4o")
            @test fc.api_key == "env-key"
        end
    end

    @testset "_make_foundry_schema — warns when no key available" begin
        # Should warn but not throw
        withenv("FOUNDRY_API_KEY" => nothing) do
            @test_logs (:warn, r"No Foundry API key") begin
                _make_foundry_schema(:openai, "https://example.com", "", "gpt-4o")
            end
        end
    end

    @testset "is_foundry dispatch" begin
        fc = _make_foundry_schema(:openai, "https://x.com", "k", "m")
        @test  is_foundry(fc)
        @test !is_foundry(PT.OpenAISchema())
        @test !is_foundry(PT.AnthropicSchema())
        @test !is_foundry(nothing)
    end
end

# ── _parse_schema with Foundry ────────────────────────────────────────────────

@testset "_parse_schema with foundry_url" begin
    fc = AltTextGenerator._parse_schema("openai";
             foundry_url        = "https://my.api.azureml.ms",
             foundry_api_key    = "k",
             foundry_deployment = "gpt-4o")
    @test fc isa FoundryConfig
    @test fc.base_schema isa PT.OpenAISchema

    fc2 = AltTextGenerator._parse_schema("anthropic";
              foundry_url        = "https://my.api.azureml.ms",
              foundry_api_key    = "k",
              foundry_deployment = "claude-3-5-sonnet")
    @test fc2 isa FoundryConfig
    @test fc2.base_schema isa PT.AnthropicSchema
end

# ── URL building in _call_aiscan_foundry ──────────────────────────────────────

if false
@testset "Foundry URL construction" begin
    img = make_test_image()

    captured = Ref{NamedTuple}()
    orig = AltTextGenerator.aiscan
    try
        @eval AltTextGenerator aiscan(args...; kwargs...) =
            (AltTextGenerator.captured_call[] = (; args, kwargs=NamedTuple(kwargs));
             (content = "alt text",))

        @eval AltTextGenerator captured_call = Ref{Any}()

        @testset "deployment appended to base URL" begin
            fc  = _make_foundry_schema(:openai,
                      "https://my.api.azureml.ms", "k", "gpt-4o")
            cfg = make_cfg(; schema=fc, foundry_url="https://my.api.azureml.ms",
                             foundry_api_key="k", foundry_deployment="gpt-4o")

            AltTextGenerator._call_aiscan_foundry(cfg, "Describe.", img)
            call = AltTextGenerator.captured_call[]

            @test occursin("gpt-4o",          call.kwargs[:api_url])
            @test occursin("azureml.ms",       call.kwargs[:api_url])
            @test call.kwargs[:api_key]       == "k"
            @test call.kwargs[:model]         == "gpt-4o"
        end

        @testset "deployment already in URL — not duplicated" begin
            url = "https://my.api.azureml.ms/openai/deployments/gpt-4o"
            fc  = _make_foundry_schema(:openai, url, "k", "gpt-4o")
            cfg = make_cfg(; schema=fc, foundry_url=url,
                             foundry_api_key="k", foundry_deployment="gpt-4o")

            AltTextGenerator._call_aiscan_foundry(cfg, "Describe.", img)
            call = AltTextGenerator.captured_call[]

            @test call.kwargs[:api_url] == url   # unchanged
        end

        @testset "falls back to cfg.model when deployment empty" begin
            fc  = _make_foundry_schema(:openai,
                      "https://my.api.azureml.ms", "k", "")
            cfg = make_cfg(; schema=fc, model="gpt4o-mini",
                             foundry_url="https://my.api.azureml.ms",
                             foundry_api_key="k", foundry_deployment="")

            AltTextGenerator._call_aiscan_foundry(cfg, "Describe.", img)
            call = AltTextGenerator.captured_call[]

            @test occursin("gpt4o-mini", call.kwargs[:api_url])
        end

    finally
        @eval AltTextGenerator aiscan = $orig
        rm(img)
    end
end
end

# ── load_config with foundry section ─────────────────────────────────────────

@testset "load_config — foundry section" begin
    tmp = mktempdir()
    write(joinpath(tmp, "alt_text_config.toml"), """
    [llm]
    model  = "gpt-4o"
    schema = "openai"

    [llm.foundry]
    url        = "https://proj.api.azureml.ms"
    api_key    = "secret"
    deployment = "gpt-4o"
    """)

    cfg = load_config(project_dir = tmp)
    @test cfg.foundry_url        == "https://proj.api.azureml.ms"
    @test cfg.foundry_api_key    == "secret"
    @test cfg.foundry_deployment == "gpt-4o"
    @test is_foundry(cfg.schema)
    @test cfg.schema.base_schema isa PT.OpenAISchema
end
