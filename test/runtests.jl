using AltTextGenerator
using Test

@testset "AltTextGenerator.jl" begin
    include("test_image_finding.jl")
    include("test_image_resolution.jl")
    include("test_toml_io.jl")
    include("test_dispatch.jl")             # ← new
    include("test_html.jl")
    include("test_markdown.jl")
    include("test_llm.jl")
    include("test_config.jl")
    include("test_context_extraction.jl")
    include("test_foundary.jl")
    include("test_prompt_templates.jl")
    include("test_ollama.jl")
end
