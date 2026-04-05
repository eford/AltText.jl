@testset "Image Finding" begin

    @testset "HTML" begin
        using Gumbo
        html = """<html><body>
            <img src="a.png">
            <img src="b.png" alt="">
            <img src="c.png" alt="has alt">
            <img src="data:image/png;base64,abc">
        </body></html>"""
        doc    = parsehtml(html)
        images = find_images(doc)

        @test length(images) == 3            # data: URI skipped
        @test images[1].src == "a.png"
        @test images[1].has_alt == false
        @test images[2].has_alt == false     # empty alt counts as missing
        @test images[3].has_alt == true
        @test all(img -> img.kind == :html, images)
    end

    @testset "Markdown — standard syntax" begin
        md     = "![](img/a.png)\n![has alt](img/b.png)\n![](img/c.png \"title\")"
        images = find_images(md)

        @test length(images) == 3
        @test images[1].has_alt == false
        @test images[2].has_alt == true
        @test images[3].src == "img/c.png"  # title stripped
        @test images[3].has_alt == false
    end

    @testset "Markdown — Franklin \\fig / \\figalt" begin
        md = """
        \\fig{/assets/img/plot.png}
        \\figalt{A plot}{/assets/img/other.png}
        \\figalt{}{/assets/img/empty.png}
        """
        images = find_images(md)

        @test length(images) == 3
        @test images[1].kind    == :fig
        @test images[1].has_alt == false
        @test images[2].kind    == :figalt
        @test images[2].has_alt == true
        @test images[3].kind    == :figalt
        @test images[3].has_alt == false
    end
end

