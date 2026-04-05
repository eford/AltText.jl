using AltTextGenerator
using AltTextGenerator: write_toml, _apply_alt_text_markdown
using Test

@testset "Markdown apply pass" begin
    tmp = mktempdir()

    md = """
# Test page

![](img/a.png)
\\fig{img/b.png}
\\figalt{}{img/c.png}
![already has alt](img/d.png)
"""
    md_path = joinpath(tmp, "page.md")
    write(md_path, md)

    write_toml(tmp, "img/a.png", :markdown, "Alt for A.")
    write_toml(tmp, "img/b.png", :fig,      "Alt for B.")
    write_toml(tmp, "img/c.png", :figalt,   "Alt for C.")

    out = _apply_alt_text_markdown(md_path; toml_dir=tmp)

    @test isfile(out)
    content = read(out, String)
    @test occursin("![Alt for A.](img/a.png)",           content)
    @test occursin("\\figalt{Alt for B.}{img/b.png}",    content)
    @test occursin("\\figalt{Alt for C.}{img/c.png}",    content)
    @test occursin("![already has alt](img/d.png)",       content)
end


