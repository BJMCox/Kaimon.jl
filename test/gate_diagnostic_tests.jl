using ReTest
using Kaimon

include(joinpath(pkgdir(Kaimon), "scripts", "gate_diagnostic.jl"))

@testset "gate diagnostic paths" begin
    @testset "honors XDG_CACHE_HOME" begin
        mktempdir() do root
            home = joinpath(root, "home")
            xdg = joinpath(root, "xdg")
            sock_dir = joinpath(xdg, "kaimon", "sock")
            mkpath(home)
            mkpath(sock_dir)

            output = mktemp() do _, io
                redirect_stdout(io) do
                    withenv("HOME" => home, "XDG_CACHE_HOME" => xdg) do
                        gate_diagnostic()
                    end
                end
                seekstart(io)
                read(io, String)
            end

            @test contains(output, "No .sock files found in $sock_dir")
        end
    end
end
