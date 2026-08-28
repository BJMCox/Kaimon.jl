using ReTest
using Kaimon

@testset "start_session progress" begin
    @testset "reports the spawn, wait, and crash phases" begin
        mktempdir() do tmp
            project = joinpath(tmp, "project")
            mkpath(project)
            write(joinpath(project, "Project.toml"), "name = \"StartSessionProgressFixture\"\n")
            write(joinpath(project, "kaimon.toml"), """
            [launch]
            julia_bin = "$(joinpath(tmp, "missing-julia"))"
            """)

            config_home = joinpath(tmp, "config")
            cache_home = joinpath(tmp, "cache")
            old_mgr = Kaimon.GATE_CONN_MGR[]
            old_sessions = lock(Kaimon.MANAGED_SESSIONS_LOCK) do
                copy(Kaimon.MANAGED_SESSIONS)
            end
            try
                withenv(
                    "XDG_CONFIG_HOME" => config_home,
                    "XDG_CACHE_HOME" => cache_home,
                ) do
                    Kaimon.GATE_CONN_MGR[] = nothing
                    Kaimon.save_projects_config([Kaimon.ProjectEntry(project, true)])

                    progress = String[]
                    result = Kaimon.start_session_tool.handler(Dict{String,Any}(
                        "project_path" => project,
                        "_on_progress" => msg -> push!(progress, msg),
                    ))

                    @test length(progress) == 3
                    @test occursin("Starting", get(progress, 1, ""))
                    @test occursin("Waiting", get(progress, 2, ""))
                    @test occursin("failed", get(progress, 3, ""))
                    @test startswith(result, "Error: Session failed to start — Spawn failed:")
                end
            finally
                Kaimon.GATE_CONN_MGR[] = old_mgr
                lock(Kaimon.MANAGED_SESSIONS_LOCK) do
                    empty!(Kaimon.MANAGED_SESSIONS)
                    append!(Kaimon.MANAGED_SESSIONS, old_sessions)
                end
            end
        end
    end

    @testset "reports the connected phase before returning success" begin
        mktempdir() do tmp
            project = joinpath(tmp, "project")
            mkpath(project)
            write(joinpath(project, "Project.toml"), "name = \"StartSessionProgressFixture\"\n")

            config_home = joinpath(tmp, "config")
            cache_home = joinpath(tmp, "cache")
            old_mgr = Kaimon.GATE_CONN_MGR[]
            old_sessions = lock(Kaimon.MANAGED_SESSIONS_LOCK) do
                copy(Kaimon.MANAGED_SESSIONS)
            end
            spawned = nothing
            try
                withenv(
                    "XDG_CONFIG_HOME" => config_home,
                    "XDG_CACHE_HOME" => cache_home,
                ) do
                    Kaimon.GATE_CONN_MGR[] = nothing
                    Kaimon.save_projects_config([Kaimon.ProjectEntry(project, true)])

                    progress = String[]
                    call = @async Kaimon.start_session_tool.handler(Dict{String,Any}(
                        "project_path" => project,
                        "_on_progress" => msg -> push!(progress, msg),
                    ))
                    while (spawned = Kaimon.find_managed_session(project)) === nothing ||
                          spawned.pty === nothing
                        sleep(0.01)
                    end
                    spawned.status = :running
                    spawned.session_key = "cafebabe"
                    result = fetch(call)

                    @test length(progress) == 3
                    @test occursin("Starting", get(progress, 1, ""))
                    @test occursin("Waiting", get(progress, 2, ""))
                    @test occursin("connected", get(progress, 3, ""))
                    @test result == "Session started. Session key: cafebabe"
                end
            finally
                spawned !== nothing && Kaimon.stop_session!(spawned)
                Kaimon.GATE_CONN_MGR[] = old_mgr
                lock(Kaimon.MANAGED_SESSIONS_LOCK) do
                    empty!(Kaimon.MANAGED_SESSIONS)
                    append!(Kaimon.MANAGED_SESSIONS, old_sessions)
                end
            end
        end
    end

    @testset "reports the timeout phase without changing the final error" begin
        mktempdir() do cache_home
            withenv("XDG_CACHE_HOME" => cache_home) do
                session = Kaimon.ManagedSession("/tmp/start-session-timeout";
                                                name = "timeout fixture")
                progress = String[]

                result = Kaimon._wait_for_managed_session_start(
                    session,
                    nothing,
                    session.name;
                    timeout = 0.0,
                    on_progress = msg -> push!(progress, msg),
                )

                @test length(progress) == 2
                @test occursin("Waiting", get(progress, 1, ""))
                @test occursin("Timed out", get(progress, 2, ""))
                @test result ==
                      "Error: Timed out waiting for session to connect (0s). The process may still be starting — check log: $(session.log_file)"
            end
        end
    end
end
