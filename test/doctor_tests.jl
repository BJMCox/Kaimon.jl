using ReTest
using Kaimon

@testset "Doctor CLI" begin
    @testset "reports missing local state without creating it" begin
        mktempdir() do root
            config_home = joinpath(root, "config")
            cache_home = joinpath(root, "cache")
            global_manifest = joinpath(root, "global", "Manifest.toml")

            withenv(
                "XDG_CONFIG_HOME" => config_home,
                "XDG_CACHE_HOME" => cache_home,
                "APPDATA" => config_home,
                "LOCALAPPDATA" => cache_home,
            ) do
                output = IOBuffer()
                handled = Kaimon._early_cli_action(
                    ["--doctor"], output; global_manifest = global_manifest)
                report = String(take!(output))

                @test handled
                @test occursin("Kaimon doctor\n", report)
                @test occursin("Kaimon version: 2.7.0", report)
                @test occursin("Kaimon source: $(dirname(@__DIR__))", report)
                @test occursin("Config path: $(joinpath(config_home, "kaimon", "config.json"))", report)
                @test occursin("Cache path: $(joinpath(cache_home, "kaimon"))", report)
                @test occursin("Config state: missing", report)
                @test occursin("Julia executable: $(joinpath(Sys.BINDIR, "julia"))", report)
                @test occursin("Global KaimonGate: absent", report)
                @test occursin("Socket metadata: 0", report)
                @test !ispath(config_home)
                @test !ispath(cache_home)
            end
        end
    end

    @testset "reports existing config, gate, and socket metadata" begin
        mktempdir() do root
            config_home = joinpath(root, "config")
            cache_home = joinpath(root, "cache")
            config_path = joinpath(config_home, "kaimon", "config.json")
            sock_dir = joinpath(cache_home, "kaimon", "sock")
            global_manifest = joinpath(root, "global", "Manifest.toml")
            mkpath(dirname(config_path))
            mkpath(sock_dir)
            mkpath(dirname(global_manifest))
            write(config_path, "{}")
            write(joinpath(sock_dir, "session-a.json"), "{}")
            write(joinpath(sock_dir, "session-b.json"), "{}")
            write(joinpath(sock_dir, "session-b.sock"), "not metadata")
            write(global_manifest, """
            manifest_format = "2.0"
            [[deps.KaimonGate]]
            path = "/tmp/KaimonGate"
            uuid = "5ee84a8c-75bd-412f-a7b8-4e6463aa635f"
            version = "1.3.0"
            """)

            withenv(
                "XDG_CONFIG_HOME" => config_home,
                "XDG_CACHE_HOME" => cache_home,
                "APPDATA" => config_home,
                "LOCALAPPDATA" => cache_home,
            ) do
                output = IOBuffer()
                @test Kaimon._early_cli_action(
                    ["--doctor"], output; global_manifest = global_manifest)
                report = String(take!(output))
                @test occursin("Config state: valid", report)
                @test occursin("Global KaimonGate: 1.3.0 (development)", report)
                @test occursin("Socket metadata: 2", report)

                write(config_path, "not valid JSON")
                @test Kaimon._early_cli_action(
                    ["--doctor"], output; global_manifest = global_manifest)
                @test occursin("Config state: invalid", String(take!(output)))
            end
        end
    end

    @testset "leaves other CLI actions for normal validation" begin
        output = IOBuffer()
        @test !Kaimon._early_cli_action(["--help"], output)
        @test isempty(String(take!(output)))
    end

    @testset "kaimon --doctor exits without creating local state" begin
        mktempdir() do root
            config_home = joinpath(root, "config")
            cache_home = joinpath(root, "cache")
            script = "using Kaimon; Kaimon.main(ARGS)"
            cmd = addenv(
                `$(Base.julia_cmd()) --startup-file=no --compiled-modules=no
                    --project=$(pkgdir(Kaimon)) -e $script -- --doctor`,
                "XDG_CONFIG_HOME" => config_home,
                "XDG_CACHE_HOME" => cache_home,
                "APPDATA" => config_home,
                "LOCALAPPDATA" => cache_home,
                "KAIMON_GATE_MODE" => "tcp",
            )

            report = read(pipeline(cmd; stderr = devnull), String)

            @test startswith(report, "Kaimon doctor\n")
            @test occursin("Config state: missing", report)
            @test occursin("Socket metadata: 0", report)
            @test !ispath(config_home)
            @test !ispath(cache_home)
        end
    end

    @testset "kaimon --doctor does not migrate legacy config" begin
        mktempdir() do root
            config_home = joinpath(root, "config")
            cache_home = joinpath(root, "cache")
            legacy_path = joinpath(config_home, "kaimon", "security.json")
            config_path = joinpath(config_home, "kaimon", "config.json")
            mkpath(dirname(legacy_path))
            write(legacy_path, "{}")
            script = "using Kaimon; Kaimon.main(ARGS)"
            cmd = addenv(
                `$(Base.julia_cmd()) --startup-file=no --project=$(pkgdir(Kaimon))
                    -e $script -- --doctor`,
                "XDG_CONFIG_HOME" => config_home,
                "XDG_CACHE_HOME" => cache_home,
                "APPDATA" => config_home,
                "LOCALAPPDATA" => cache_home,
            )

            report = read(pipeline(cmd; stderr = devnull), String)

            @test occursin("Config state: missing", report)
            @test isfile(legacy_path)
            @test !ispath(config_path)
        end
    end
end
