# test/test_config.jl

using AltTextGenerator
using AltTextGenerator: load_config, merge_config, write_default_config,
                        AltTextConfig, DEFAULT_PROMPT, DEFAULT_CONTEXT_PROMPT,
                        DEFAULT_CONFIG, PROMPT_TEMPLATES,
                        project_config_path, user_config_path,
                        _parse_schema, _parse_http_kwargs, _get,
                        FoundryConfig, is_foundry
import PromptingTools as PT
using TOML
using Test

@testset "Configuration" begin

    @testset "_parse_schema" begin
        @test _parse_schema(nothing)    === nothing
        @test _parse_schema("")         === nothing
        @test _parse_schema("openai")   isa PT.OpenAISchema
        @test _parse_schema("anthropic") isa PT.AnthropicSchema
        @test _parse_schema("ollama")   isa PT.OllamaSchema
        @test_throws ArgumentError _parse_schema("unknown_backend")
    end

    @testset "_parse_http_kwargs" begin
        @test _parse_http_kwargs(Dict()) == (;)
        @test _parse_http_kwargs("not a dict") == (;)
        nt = _parse_http_kwargs(Dict("timeout" => 90, "proxy" => "http://p:8080"))
        @test nt.timeout == 90
        @test nt.proxy   == "http://p:8080"
    end

    @testset "_get — safe nested lookup" begin
        d = Dict("a" => Dict("b" => Dict("c" => 42)))
        @test _get(d, "a", "b", "c") == 42
        @test _get(d, "a", "b", "x") === nothing
        @test _get(d, "a", "z", "c") === nothing
        # Non-dict intermediate value
        d2 = Dict("a" => 99)
        @test _get(d2, "a", "b") === nothing
    end

    @testset "load_config — pure defaults" begin
        cfg = load_config(project_dir = tempdir())
        @test cfg.model       == DEFAULT_CONFIG.model
        @test cfg.schema      === nothing
        @test cfg.http_kwargs == (;)
        @test cfg.prompt      == strip(DEFAULT_PROMPT)
    end

    @testset "load_config — project config file" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [llm]
        model  = "gpt4o-mini"
        schema = "openai"

        [llm.http_kwargs]
        timeout = 45

        [prompt]
        template = "Describe this image briefly."
        """)

        cfg = load_config(project_dir = tmp)
        @test cfg.model               == "gpt4o-mini"
        @test cfg.schema              isa PT.OpenAISchema
        @test cfg.http_kwargs.timeout == 45
        @test cfg.prompt              == "Describe this image briefly."
    end

    @testset "load_config — explicit config_file" begin
        tmp      = mktempdir()
        cfg_path = joinpath(tmp, "custom.toml")
        write(cfg_path, """
        [llm]
        model = "llava"
        schema = "ollama"
        """)

        cfg = load_config(config_file = cfg_path)
        @test cfg.model  == "llava"
        @test cfg.schema isa PT.OllamaSchema
        @test cfg.prompt == strip(DEFAULT_PROMPT)
    end

    @testset "load_config — partial override" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        template = "One sentence only."
        """)

        cfg = load_config(project_dir = tmp)
        @test cfg.model  == DEFAULT_CONFIG.model
        @test cfg.prompt == "One sentence only."
    end

    # Fix 8: context prompt auto-selected from main preset
    @testset "load_config — context prompt auto-selection" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        preset = "scientific"

        [context]
        use_context = true
        """)

        cfg = load_config(project_dir = tmp)
        @test cfg.prompt         == PROMPT_TEMPLATES[:scientific]
        @test cfg.context_prompt == PROMPT_TEMPLATES[:context_scientific]
    end

    @testset "load_config — explicit context preset overrides auto" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        preset = "scientific"

        [prompt.context]
        preset = "context_detailed"
        """)

        cfg = load_config(project_dir = tmp)
        @test cfg.prompt         == PROMPT_TEMPLATES[:scientific]
        @test cfg.context_prompt == PROMPT_TEMPLATES[:context_detailed]
    end

    @testset "merge_config — call-site overrides" begin
        base = load_config(project_dir = tempdir())

        cfg2 = merge_config(base; model = "gpt4o-mini")
        @test cfg2.model  == "gpt4o-mini"
        @test cfg2.prompt == base.prompt

        cfg3 = merge_config(base; schema = PT.AnthropicSchema())
        @test cfg3.schema isa PT.AnthropicSchema

        cfg4 = merge_config(base; http_kwargs = (; timeout = 99))
        @test cfg4.http_kwargs.timeout == 99

        cfg5 = merge_config(base; prompt = "Custom prompt.")
        @test cfg5.prompt == "Custom prompt."

        cfg6 = merge_config(base)
        @test cfg6.model  == base.model
        @test cfg6.prompt == base.prompt
    end

    # Fix 7: Foundry+Anthropic schema re-inference
    @testset "merge_config — Foundry+Anthropic re-inference" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [llm]
        model  = "claude-3-5-sonnet"
        schema = "anthropic"

        [llm.foundry]
        url        = "https://proj.api.azureml.ms"
        api_key    = "key1"
        deployment = "claude-3-5-sonnet"
        """)

        base = load_config(project_dir = tmp)
        @test is_foundry(base.schema)
        @test base.schema.base_schema isa PT.AnthropicSchema

        # Change the API key — schema should be re-built as Anthropic, not OpenAI
        updated = merge_config(base; foundry_api_key = "key2")
        @test is_foundry(updated.schema)
        @test updated.schema.base_schema isa PT.AnthropicSchema
        @test updated.schema.api_key == "key2"
    end

    @testset "merge_config — Foundry+OpenAI re-inference" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [llm]
        model  = "gpt-4o"
        schema = "openai"

        [llm.foundry]
        url        = "https://proj.api.azureml.ms"
        api_key    = "key1"
        deployment = "gpt-4o"
        """)

        base = load_config(project_dir = tmp)
        updated = merge_config(base; foundry_api_key = "key2")
        @test is_foundry(updated.schema)
        @test updated.schema.base_schema isa PT.OpenAISchema
    end

    @testset "write_default_config" begin
        tmp  = mktempdir()
        path = joinpath(tmp, "alt_text_config.toml")
        write_default_config(path)

        @test isfile(path)
        data = TOML.parsefile(path)
        @test haskey(data, "llm")
        @test haskey(data, "prompt")
        @test data["llm"]["model"] == DEFAULT_CONFIG.model

        @test_throws ErrorException write_default_config(path)
    end

    @testset "priority: call-site > project config > defaults" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [llm]
        model = "from-file"
        """)

        base = load_config(project_dir = tmp)
        @test base.model == "from-file"

        final = merge_config(base; model = "from-callsite")
        @test final.model == "from-callsite"
    end
end
