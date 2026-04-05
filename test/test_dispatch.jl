# test/test_dispatch.jl

using AltTextGenerator
using AltTextGenerator: _detect_format
using Test

@testset "Format Detection & Dispatch" begin

    @testset "_detect_format" begin
        @test _detect_format("page.html")       == :html
        @test _detect_format("page.htm")        == :html
        @test _detect_format("page.HTML")        == :html
        @test _detect_format("page.md")          == :markdown
        @test _detect_format("page.markdown")    == :markdown
        @test _detect_format("page.franklin")    == :markdown
        @test _detect_format("https://example.com/page") == :html
        @test _detect_format("http://example.com/page")  == :html

        # Unknown extension — warns and defaults to :html
        @test_logs (:warn, r"Cannot detect format") _detect_format("page.txt")
    end

    @testset "generate_alt_text rejects unknown format" begin
        @test_throws ErrorException generate_alt_text("page.html"; format=:pdf)
    end

    @testset "apply_alt_text rejects unknown format" begin
        @test_throws ErrorException apply_alt_text("page.html"; format=:pdf)
    end
end


