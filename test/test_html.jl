using AltTextGenerator
using AltTextGenerator: write_toml, _apply_alt_text_html
using TOML
using Test

@testset "HTML apply pass" begin
    tmp = mktempdir()

    html = """<!DOCTYPE html>
<html><body>
  <img src="a.png">
  <img src="b.png" alt="existing">
</body></html>"""

    html_path = joinpath(tmp, "page.html")
    write(html_path, html)

    write_toml(tmp, "a.png", :html, "A descriptive alt.")

    out = _apply_alt_text_html(html_path; toml_dir=tmp)

    @test isfile(out)
    content = read(out, String)
    @test occursin("alt=\"A descriptive alt.\"", content)
    @test occursin("alt=\"existing\"", content)
end

@testset "HTML apply — require_reviewed" begin
    tmp = mktempdir()

    html = """<html><body><img src="c.png"></body></html>"""
    write(joinpath(tmp, "page.html"), html)

    path = write_toml(tmp, "c.png", :html, "Alt for C.")
    # Not reviewed yet — should not apply
    out = _apply_alt_text_html(joinpath(tmp, "page.html");
              toml_dir=tmp, require_reviewed=true)
    @test out == ""   # no applicable TOMLs → empty string

    # Mark as reviewed
    data = TOML.parsefile(path)
    data["reviewed"] = true
    open(path, "w") do io; TOML.print(io, data) end

    out2 = _apply_alt_text_html(joinpath(tmp, "page.html");
               toml_dir=tmp, require_reviewed=true)
    @test isfile(out2)
    @test occursin("alt=\"Alt for C.\"", read(out2, String))
end
