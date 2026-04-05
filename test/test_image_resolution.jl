# test/test_image_resolution.jl

using AltTextGenerator
using AltTextGenerator: resolve_image, detect_site_root
using Test

@testset "Image Resolution" begin
    tmp = mktempdir()
    assets = mkpath(joinpath(tmp, "_assets", "img"))
    img    = joinpath(assets, "test.png")
    write(img, "")

    md_dir  = mkpath(joinpath(tmp, "pages"))
    md_file = joinpath(md_dir, "index.md")
    write(md_file, "")

    @testset "Relative path from md file" begin
        local_img = joinpath(md_dir, "local.png")
        write(local_img, "")
        resolved, is_remote = resolve_image("local.png", md_file; site_root=tmp)
        @test resolved == local_img
        @test is_remote == false
    end

    @testset "Franklin _assets path" begin
        resolved, is_remote = resolve_image("/assets/img/test.png", md_file; site_root=tmp)
        @test isfile(resolved)
        @test is_remote == false
    end

    # Fix 2: both http:// and https:// must be detected as remote
    @testset "Remote URL — https" begin
        resolved, is_remote = resolve_image("https://example.com/img.png", md_file)
        @test resolved == "https://example.com/img.png"
        @test is_remote == true
    end

    @testset "Remote URL — http" begin
        resolved, is_remote = resolve_image("http://example.com/img.png", md_file)
        @test resolved == "http://example.com/img.png"
        @test is_remote == true
    end

    @testset "data: URI" begin
        resolved, is_remote = resolve_image("data:image/png;base64,abc", md_file)
        @test is_remote == false
    end

    @testset "detect_site_root" begin
        root = detect_site_root(md_dir)
        @test root == tmp
    end
end
