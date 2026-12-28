using GLViskit
using Test

if Sys.islinux() && !haskey(ENV, "DISPLAY") && !haskey(ENV, "WAYLAND_DISPLAY")
    get!(ENV, "SDL_VIDEODRIVER", "offscreen")
end

@testset "GLViskit" begin
    @test GLViskit.lib isa AbstractString
    @test get_time_seconds() isa Real

    win = if get(ENV, "GLVISKIT_TEST_GL", "1") == "0"
        @info "GLVISKIT_TEST_GL=0; skipping rendering tests"
        nothing
    else
        try
            create_window("test", 64, 64)
        catch err
            @warn "no GL context available; skipping rendering tests" err
            nothing
        end
    end

    if win !== nothing
        rl = create_render_list()
        add_render_list!(win, rl)

        @testset "render list batches" begin
            @test point!(rl, zeros(Float32, 3, 5)) === rl
            @test point!(rl, rand(3, 4), colors=rand(4, 4), sizes=rand(4)) === rl  # Float64 cast
            @test circle!(rl, zeros(Float32, 3, 3)) === rl
            @test line!(rl, zeros(Float32, 3, 6), ones(Float32, 3, 6)) === rl
            @test polygon!(rl, zeros(Float32, 3, 4)) === rl              # single
            @test polygon!(rl, zeros(Float32, 3, 4, 2)) === rl           # batch of 2
            @test polyline!(rl, zeros(Float32, 3, 5, 3)) === rl
            @test fill_polygon!(rl, zeros(Float32, 3, 5), colors=rand(Float32, 4, 5)) === rl
            @test triangles!(rl, zeros(Float32, 3, 4), Int32[0 1; 1 2; 2 3]) === rl

            # scalar convenience forms
            @test point!(rl, [0.0, 1.0, 2.0], color=[1, 0, 0, 1], size=3) === rl
            @test line!(rl, [0, 0, 0], [1, 1, 1]) === rl
        end

        @testset "sizes without colors" begin
            function shot(draw)
                rl2 = create_render_list()
                add_render_list!(win, rl2)
                draw(rl2)
                render(win)
                render(win)
                rl2.enabled = false
                return capture_rgba(win)
            end
            pt = Float32[0; 0; -3;;]
            big = shot(l -> circle!(l, pt, colors=ones(4, 1), sizes=[20]))
            @test shot(l -> circle!(l, pt, sizes=[20])) == big
            @test shot(l -> circle!(l, pt)) != big
        end

        @testset "path and mesh" begin
            p = path_begin(rl)
            line_to!(p, zeros(Float32, 3, 4))
            close!(p)

            m = mesh_begin(rl)
            idx = vertex!(m, zeros(Float32, 3, 6))
            @test idx == 0:5
            triangle!(m, Int32[0 3; 1 4; 2 5])
            @test vertex!(m, [1.0, 2.0, 3.0]) == 6
            triangle!(m, 0, 1, 2)
            @test vertex_count(m) == 7
        end

        @testset "getters" begin
            for h in (create_render_list(), path_begin(rl), mesh_begin(rl))
                color!(h, (0.25, 0.5, 0.75, 1))
                @test get_color(h) == (0.25f0, 0.5f0, 0.75f0, 1.0f0)
            end
            p = path_begin(rl)
            size!(p, 3)
            @test get_size(p) == 3
            @test size(capture_rgba(win)) == (4, win.size_in_pixels...)
        end

        @testset "cursors" begin
            rl2 = create_render_list()
            add_render_list!(win, rl2)
            draw(z) = (line!(rl2, [0, 0, z], [1, 1, z]); text!(rl2, "abc", [0, 0, z], [0, 0]))
            a = cursor(rl2)
            draw(0)
            b = cursor(rl2)
            draw(1)
            c = cursor(rl2)

            size!(rl2, 2)
            @test replace!(() -> (size!(rl2, 5); draw(2)), rl2, a, b) === rl2
            @test cursor(rl2) == c                                       # nothing appended
            @test get_size(rl2) == 2                           # state restored
            render()
            @test replace!(() -> nothing, rl2, a, c) === rl2             # erase
            render()
            @test_throws ErrorException replace!(() -> draw(0), rl2, b, a)
            @test_throws ErrorException replace!(rl2, a, b) do           # does not fit
                draw(0)
                draw(0)
            end
            p = path_begin(rl2)
            @test_throws ErrorException replace!(() -> line_to!(p, [0, 0, 0]), rl2, a, b)
            line_to!(p, [0, 0, 0])                                       # scope was closed
            clear!(rl2)
            @test_throws ErrorException replace!(() -> nothing, rl2, a, b)
        end

        @testset "validation" begin
            @test_throws ArgumentError point!(rl, zeros(Float32, 2, 5))      # wrong rows
            @test_throws ArgumentError point!(rl, zeros(Float32, 3, 5), colors=zeros(Float32, 4, 4))
            @test_throws BoundsError triangles!(rl, zeros(Float32, 3, 2), Int32[0; 9; 1;;])
        end

        @testset "camera" begin
            cam = win.camera
            cam.position = (1, 2, 3)
            @test all(isapprox.(cam.position, (1.0f0, 2.0f0, 3.0f0)))
            cam.distance = 5
            @test cam.distance ≈ 5.0f0
            @test size(calculate_transform(cam)) == (4, 4)
        end

        @testset "controllers" begin
            win.controller = SphericalController()
            c = win.controller
            c.mouse_sensitivity = 0.25
            @test c.mouse_sensitivity ≈ 0.25f0
            @test c.type === :spherical
            @test NullController().type === :null
            @test FirstPersonController().type === :first_person
        end
    end
end
