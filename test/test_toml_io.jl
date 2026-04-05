# test/test_toml_io.jl

using AltTextGenerator
using AltTextGenerator: write_toml, load_toml_map, toml_path_for
using TOML
using Test

@testset "TOML I/O" begin
    tmp = mktempdir()

    @testset "write_toml creates file" begin
        path = write_toml(tmp, "/assets/img/hero.png", :markdown, "A hero image.")
        @test isfile(path)
        data = TOML.parsefile(path)
        @test data["alt_text"]  == "A hero image."
        @test data["reviewed"]  == false
        @test data["kind"]      == "markdown"
        @test data["filename"]  == "hero.png"
        @test data["src"]       == "/assets/img/hero.png"
    end

    @testset "write_toml skips existing (force=false)" begin
        write_toml(tmp, "/assets/img/hero.png", :markdown, "Original.")
        write_toml(tmp, "/assets/img/hero.png", :markdown, "Should not overwrite.")
        data = TOML.parsefile(toml_path_for("/assets/img/hero.png", tmp))
        @test data["alt_text"] == "A hero image."   # unchanged from first write
    end

    @testset "write_toml overwrites with force=true" begin
        path = write_toml(tmp, "/assets/img/hero.png", :markdown, "Overwritten.";
                          force=true)
        data = TOML.parsefile(path)
        @test data["alt_text"] == "Overwritten."
        # Backup should exist
        @test isfile(path * ".bak")
    end

    @testset "load_toml_map — basic" begin
        dir = mktempdir()
        write_toml(dir, "img/a.png", :html, "Alt for A.")
        write_toml(dir, "img/b.png", :fig,  "Alt for B.")
        m = load_toml_map(dir)
        @test m["img/a.png"] == "Alt for A."
        @test m["img/b.png"] == "Alt for B."
    end

    # Fix 1: operator precedence — entries with empty src must be skipped
    @testset "load_toml_map — skips empty src" begin
        dir = mktempdir()
        # Manually write a TOML with empty src
        open(joinpath(dir, "bad.toml"), "w") do io
            TOML.print(io, Dict("src" => "", "alt_text" => "Should be skipped"))
        end
        m = load_toml_map(dir)
        @test !haskey(m, "")
        @test isempty(m)
    end

    # Fix 1: entries with empty alt_text must also be skipped
    @testset "load_toml_map — skips empty alt_text" begin
        dir = mktempdir()
        open(joinpath(dir, "noalt.toml"), "w") do io
            TOML.print(io, Dict("src" => "img/x.png", "alt_text" => ""))
        end
        m = load_toml_map(dir)
        @test isempty(m)
    end

    # Fix 19: require_reviewed
    @testset "load_toml_map — require_reviewed" begin
        dir = mktempdir()
        write_toml(dir, "img/reviewed.png", :html, "Reviewed alt."; force=true)
        write_toml(dir, "img/pending.png",  :html, "Pending alt.";  force=true)

        # Mark one as reviewed
        path_r = toml_path_for("img/reviewed.png", dir)
        data_r = TOML.parsefile(path_r)
        data_r["reviewed"] = true
        open(path_r, "w") do io; TOML.print(io, data_r) end

        m_all = load_toml_map(dir; require_reviewed=false)
        @test length(m_all) == 2

        m_rev = load_toml_map(dir; require_reviewed=true)
        @test length(m_rev) == 1
        @test haskey(m_rev, "img/reviewed.png")
        @test !haskey(m_rev, "img/pending.png")
    end

    # Fix 14: filename collision
    @testset "toml_path_for — collision detection" begin
        dir = mktempdir()

        # First image
        path1 = write_toml(dir, "dir_a/photo.png", :html, "Photo A.")
        @test basename(path1) == "photo.png.toml"

        # Second image with same basename but different src
        path2 = toml_path_for("dir_b/photo.png", dir)
        @test path2 != path1
        @test occursin("photo.png.", basename(path2))
        @test endswith(path2, ".toml")

        # Same src should return the same path
        path1_again = toml_path_for("dir_a/photo.png", dir)
        @test path1_again == path1
    end
end

