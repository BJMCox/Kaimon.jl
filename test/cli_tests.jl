using ReTest
using Kaimon
using TOML

function run_kaimon_cli(args...)
    project = dirname(Base.active_project())
    output = IOBuffer()
    command = `$(Base.julia_cmd()) --startup-file=no --project=$project -m Kaimon $(collect(args))`
    process = run(pipeline(ignorestatus(command); stdout = output, stderr = output))
    return process.exitcode, String(take!(output))
end

@testset "CLI help and version" begin
    status, output = run_kaimon_cli("--help")
    @test status == 0
    @test occursin("Usage: kaimon [options]", output)

    status, output = run_kaimon_cli("--version")
    expected_version = TOML.parsefile(joinpath(pkgdir(Kaimon), "Project.toml"))["version"]
    @test status == 0
    @test strip(output) == "Kaimon $expected_version"
end

@testset "CLI port validation" begin
    for args in (("--port",), ("--port", "--help"))
        status, output = run_kaimon_cli(args...)
        @test status != 0
        @test occursin("Option --port requires a value", output)
    end

    status, output = run_kaimon_cli("--port", "not-a-port")
    @test status != 0
    @test occursin("Invalid port: not-a-port", output)

    for port in ("0", "65536")
        status, output = run_kaimon_cli("--port", port, "--help")
        @test status != 0
        @test occursin("Port must be between 1 and 65535: $port", output)
    end

    for port in ("1", "3001", "65535")
        status, output = run_kaimon_cli("--port", port, "--help")
        @test status == 0
        @test occursin("Usage: kaimon [options]", output)
    end
end

@testset "CLI theme validation" begin
    for theme in ("kokaku", "esper", "motoko", "neuromancer", "kaneda")
        status, output = run_kaimon_cli("--theme", theme, "--help")
        @test status == 0
        @test occursin("Usage: kaimon [options]", output)
    end

    status, output = run_kaimon_cli("--theme")
    @test status != 0
    @test occursin("Option --theme requires a value", output)

    status, output = run_kaimon_cli("--theme", "nonexistent")
    @test status != 0
    @test occursin("Unknown theme: nonexistent", output)
end

@testset "CLI rejects unknown arguments" begin
    status, output = run_kaimon_cli("--unknown")
    @test status != 0
    @test occursin("Unknown argument: --unknown", output)
end
