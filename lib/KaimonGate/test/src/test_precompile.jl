using Test
using KaimonGate

@testset "clean runtime state" begin
    @test isempty(KaimonGate._SESSION_ID[])
    @test KaimonGate._START_TIME[] == 0.0
    @test isempty(KaimonGate._ORIGINAL_ARGV[])
    @test KaimonGate._TCP_PORT[] == 0
    @test KaimonGate._TCP_STREAM_PORT[] == 0
    @test !KaimonGate._INFILTRATOR_DISABLED[]
end
