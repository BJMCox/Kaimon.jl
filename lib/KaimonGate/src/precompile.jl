using PrecompileTools

@compile_workload begin
    mktempdir() do cache_dir
        withenv("XDG_CACHE_HOME" => cache_dir) do
            redirect_stdout(devnull) do
                serve(force = true, mode = :tcp, discoverable = false, infiltrator = false)
                stop()
            end
        end
    end

    empty!(_ORIGINAL_ARGV[])
    _SESSION_ID[] = ""
    _START_TIME[] = 0.0
    _TCP_PORT[] = 0
    _TCP_STREAM_PORT[] = 0
    _INFILTRATOR_DISABLED[] = false
end
