# test/test_context_extraction.jl

using AltTextGenerator
using AltTextGenerator: extract_html_context, extract_markdown_context,
                        render_context_prompt, _trim_context, _regex_escape
using Test

@testset "Context Extraction" begin

    # ── HTML ─────────────────────────────────────────────────────────────────
    @testset "HTML context — basic" begin
        html = """<html><body>
<h2>Our Research</h2>
<p>We study marine biology.</p>
<img src="ocean.png" alt="">
<p>Figure 1: Pacific Ocean survey results.</p>
</body></html>"""

        ctx = extract_html_context(html, "ocean.png"; context_chars=200)
        @test !isempty(ctx)
        @test occursin("[IMAGE]", ctx)
        @test occursin("marine biology", ctx)
        @test occursin("Pacific Ocean", ctx)
    end

    # Fix 11: whitespace around = in src attribute
    @testset "HTML context — whitespace around =" begin
        html = """<html><body>
<p>Before</p>
<img src = "spaced.png" >
<p>After</p>
</body></html>"""

        ctx = extract_html_context(html, "spaced.png"; context_chars=200)
        @test !isempty(ctx)
        @test occursin("[IMAGE]", ctx)
        @test occursin("Before", ctx)
        @test occursin("After", ctx)
    end

    @testset "HTML context — src not found" begin
        html = "<html><body><img src='other.png'></body></html>"
        ctx  = extract_html_context(html, "missing.png"; context_chars=200)
        @test isempty(ctx)
    end

    @testset "HTML context — respects context_chars limit" begin
        padding = "x " ^ 1000
        html    = "<html><body>$(padding)<img src=\"a.png\">$(padding)</body></html>"
        ctx     = extract_html_context(html, "a.png"; context_chars=100)
        @test occursin("[IMAGE]", ctx)
        parts = split(ctx, "[IMAGE]")
        @test length(strip(parts[1])) <= 100
        @test length(strip(parts[2])) <= 100
    end

    # ── Markdown ──────────────────────────────────────────────────────────────
    @testset "Markdown context — standard syntax" begin
        md = """
## Results

The chart below shows annual temperature trends.

![](plots/temp.png)

Values increased by 2°C over the study period.
"""
        ctx = extract_markdown_context(md, "plots/temp.png"; context_chars=200)
        @test !isempty(ctx)
        @test occursin("[IMAGE]", ctx)
        @test occursin("temperature trends", ctx)
        @test occursin("2°C", ctx)
    end

    @testset "Markdown context — Franklin \\fig" begin
        md = "### Figure 3\n\n\\fig{/assets/img/plot.png}\n\n*Caption: Regression results.*"
        ctx = extract_markdown_context(md, "/assets/img/plot.png"; context_chars=200)
        @test occursin("Figure 3", ctx)
        @test occursin("Regression results", ctx)
    end

    @testset "Markdown context — Franklin \\figalt" begin
        md = "Before text\n\\figalt{}{img/x.png}\nAfter text"
        ctx = extract_markdown_context(md, "img/x.png"; context_chars=200)
        @test occursin("Before text", ctx)
        @test occursin("After text",  ctx)
    end

    @testset "Markdown context — src not found" begin
        @test isempty(extract_markdown_context("![](a.png)", "b.png"; context_chars=200))
    end

    # Fix 5: multibyte characters must not cause StringIndexError
    @testset "Markdown context — multibyte UTF-8" begin
        md = "Ünïcödé héàdér\n\n![](图片.png)\n\nTéxt with émojis 🎉🎊"
        ctx = extract_markdown_context(md, "图片.png"; context_chars=50)
        @test !isempty(ctx)
        @test occursin("[IMAGE]", ctx)
    end

    # ── _trim_context ─────────────────────────────────────────────────────────
    @testset "_trim_context — character-safe" begin
        s = "café résumé naïve"
        trimmed = _trim_context(s, 5, :after)
        @test length(trimmed) <= 5
        # Must not throw StringIndexError
        @test trimmed isa String

        trimmed_b = _trim_context(s, 5, :before)
        @test length(trimmed_b) <= 5
        @test trimmed_b isa String
    end

    @testset "_trim_context — short string returned as-is" begin
        @test _trim_context("abc", 10, :before) == "abc"
        @test _trim_context("abc", 10, :after)  == "abc"
        @test _trim_context("",    10, :before)  == ""
    end

    # ── _regex_escape ─────────────────────────────────────────────────────────
    # Fix 6: comprehensive metacharacter escaping
    @testset "_regex_escape" begin
        @test _regex_escape("a.b")    == "a\\.b"
        @test _regex_escape("a+b")    == "a\\+b"
        @test _regex_escape("a*b")    == "a\\*b"
        @test _regex_escape("a?b")    == "a\\?b"
        @test _regex_escape("a(b)")   == "a\\(b\\)"
        @test _regex_escape("a[b]")   == "a\\[b\\]"
        @test _regex_escape("a{b}")   == "a\\{b\\}"
        @test _regex_escape("a^b")    == "a\\^b"
        @test _regex_escape("a\$b")   == "a\\\$b"
        @test _regex_escape("a|b")    == "a\\|b"
        @test _regex_escape("a-b")    == "a\\-b"
        @test _regex_escape("a\\b")   == "a\\\\b"
        @test _regex_escape("simple") == "simple"

        # Verify the escaped string works as a literal regex
        for s in ["file.png", "path/to/img (1).png", "a+b[c].jpg"]
            pat = Regex(_regex_escape(s))
            @test occursin(pat, s)
        end
    end

    # ── render_context_prompt ─────────────────────────────────────────────────
    @testset "render_context_prompt" begin
        template = "Source: {{source_type}}\n---\n{{context}}"
        result   = render_context_prompt(template, "some context", "Markdown")
        @test occursin("Source: Markdown", result)
        @test occursin("some context",     result)
        @test !occursin("{{source_type}}", result)
        @test !occursin("{{context}}",     result)
    end
end
