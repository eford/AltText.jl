# test/test_prompt_templates.jl

using AltTextGenerator
using AltTextGenerator: PROMPT_TEMPLATES, resolve_prompt,
                        DEFAULT_PROMPT, DEFAULT_CONTEXT_PROMPT
using Test

@testset "Prompt Templates" begin

    @testset "PROMPT_TEMPLATES contains expected presets" begin
        expected = [:default, :concise, :detailed, :scientific,
                    :ecommerce, :seo,
                    :context_default, :context_detailed, :context_scientific]
        for k in expected
            @test haskey(PROMPT_TEMPLATES, k) "Missing preset :$k"
        end
    end

    @testset "All context templates contain required placeholders" begin
        for key in [:context_default, :context_detailed, :context_scientific]
            t = PROMPT_TEMPLATES[key]
            @test occursin("{{context}}",     t) "$(key) missing {{context}}"
            @test occursin("{{source_type}}", t) "$(key) missing {{source_type}}"
        end
    end

    @testset "Non-context templates do not contain placeholders" begin
        for key in [:default, :concise, :detailed, :scientific, :ecommerce, :seo]
            t = PROMPT_TEMPLATES[key]
            @test !occursin("{{context}}", t) "$(key) should not have {{context}}"
        end
    end

    @testset "resolve_prompt — preset name lookup" begin
        @test resolve_prompt("concise")    == PROMPT_TEMPLATES[:concise]
        @test resolve_prompt("scientific") == PROMPT_TEMPLATES[:scientific]
        @test resolve_prompt("DETAILED")   == PROMPT_TEMPLATES[:detailed]   # case-insensitive
    end

    @testset "resolve_prompt — auto context variant" begin
        @test resolve_prompt("scientific",  true) == PROMPT_TEMPLATES[:context_scientific]
        @test resolve_prompt("detailed",    true) == PROMPT_TEMPLATES[:context_detailed]
        @test resolve_prompt("default",     true) == PROMPT_TEMPLATES[:context_default]
    end

    @testset "resolve_prompt — explicit context preset not auto-promoted" begin
        # If the user already asked for context_scientific, return it as-is
        @test resolve_prompt("context_scientific", false) ==
              PROMPT_TEMPLATES[:context_scientific]
        @test resolve_prompt("context_scientific", true)  ==
              PROMPT_TEMPLATES[:context_scientific]
    end

    @testset "resolve_prompt — literal template passthrough" begin
        custom = "Describe this image in exactly three words."
        @test resolve_prompt(custom) == custom
    end

    @testset "resolve_prompt — empty string returns default" begin
        @test resolve_prompt("",       false) == DEFAULT_PROMPT
        @test resolve_prompt("",       true)  == DEFAULT_CONTEXT_PROMPT
    end

    @testset "load_config — prompt.preset" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        preset = "scientific"
        """)
        cfg = load_config(project_dir = tmp)
        @test cfg.prompt == PROMPT_TEMPLATES[:scientific]
    end

    @testset "load_config — prompt.template overrides preset" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        preset   = "concise"
        template = "Custom template."
        """)
        cfg = load_config(project_dir = tmp)
        @test cfg.prompt == "Custom template."
    end

    @testset "load_config — context preset auto-selected" begin
        tmp = mktempdir()
        write(joinpath(tmp, "alt_text_config.toml"), """
        [prompt]
        preset = "scientific"

        [context]
        use_context = true
        """)
        cfg = load_config(project_dir = tmp)
        # No [prompt.context] section → auto-selects context_scientific
        @test cfg.context_prompt == PROMPT_TEMPLATES[:context_scientific]
    end

    @testset "merge_config — prompt preset name" begin
        base = load_config(project_dir = tempdir())
        cfg  = merge_config(base; prompt = "ecommerce")
        @test cfg.prompt == PROMPT_TEMPLATES[:ecommerce]
    end

    @testset "list_prompt_presets does not throw" begin
        @test_nowarn list_prompt_presets()
        @test_nowarn list_prompt_presets(verbose=true)
    end
end
