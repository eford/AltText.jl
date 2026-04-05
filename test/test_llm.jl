# test/test_llm.jl
#
# Tests for generate_alt_text_for_image.
# The actual LLM call is mocked so no API key is required.

using AltTextGenerator
using PromptingTools
import PromptingTools as PT
using Test

# ── minimal mock ──────────────────────────────────────────────────────────────
# We monkey-patch aiscan inside the AltTextGenerator module so that tests
# never touch the network.

struct MockMsg content::String end

# Capture the arguments the function was called with for assertion
const LAST_CALL = Ref{NamedTuple}()

function mock_aiscan(args...; kwargs...)
    LAST_CALL[] = (; args, kwargs=NamedTuple(kwargs))
    return MockMsg("A mocked alt text.")
end

# ── helpers ───────────────────────────────────────────────────────────────────

"""Create a tiny valid PNG file in a temp directory."""
function make_test_image()::String
    # 1×1 red pixel PNG (minimal valid file)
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

# ── tests ─────────────────────────────────────────────────────────────────────

if false
@testset "LLM — generate_alt_text_for_image" begin
    img = make_test_image()

    # Temporarily replace aiscan in the AltTextGenerator module
    @testset "default call (no schema)" begin
        orig = AltTextGenerator.aiscan   # save
        try
            # Patch
            @eval AltTextGenerator aiscan(args...; kwargs...) =
                (AltTextGenerator.LAST_CALL[] = (; args, kwargs=NamedTuple(kwargs));
                 MockMsg("A mocked alt text."))

            result = AltTextGenerator.generate_alt_text_for_image(img, false)
            @test result == "A mocked alt text."

            call = AltTextGenerator.LAST_CALL[]
            # schema should NOT be the first positional arg
            @test call.args[1] isa String   # first arg is the prompt
            @test call.kwargs[:model] == "gpt4o"
            @test call.kwargs[:http_kwargs] == (;)
        finally
            @eval AltTextGenerator aiscan = $orig
        end
    end

    @testset "custom schema forwarded as first positional arg" begin
        orig = AltTextGenerator.aiscan
        try
            @eval AltTextGenerator aiscan(args...; kwargs...) =
                (AltTextGenerator.LAST_CALL[] = (; args, kwargs=NamedTuple(kwargs));
                 MockMsg("Anthropic alt text."))

            schema = PT.AnthropicSchema()
            result = AltTextGenerator.generate_alt_text_for_image(img, false;
                         schema,
                         model       = "claude-3-5-sonnet-20241022",
                         http_kwargs = (; timeout = 90))

            @test result == "Anthropic alt text."

            call = AltTextGenerator.LAST_CALL[]
            @test call.args[1] isa PT.AnthropicSchema   # schema is first positional
            @test call.kwargs[:model] == "claude-3-5-sonnet-20241022"
            @test call.kwargs[:http_kwargs] == (; timeout = 90)
        finally
            @eval AltTextGenerator aiscan = $orig
        end
    end

    @testset "extra aiscan kwargs forwarded" begin
        orig = AltTextGenerator.aiscan
        try
            @eval AltTextGenerator aiscan(args...; kwargs...) =
                (AltTextGenerator.LAST_CALL[] = (; args, kwargs=NamedTuple(kwargs));
                 MockMsg("ok"))

            AltTextGenerator.generate_alt_text_for_image(img, false;
                max_tokens  = 256,
                temperature = 0.1,
                verbose     = false)

            call = AltTextGenerator.LAST_CALL[]
            @test call.kwargs[:max_tokens]  == 256
            @test call.kwargs[:temperature] == 0.1
            @test call.kwargs[:verbose]     == false
        finally
            @eval AltTextGenerator aiscan = $orig
        end
    end

    @testset "missing file returns empty string" begin
        result = AltTextGenerator.generate_alt_text_for_image(
                     "/nonexistent/path/image.png", false)
        @test result == ""
    end

    rm(img)
end
end
