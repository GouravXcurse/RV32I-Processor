# ============================================================================
# Windows PowerShell Runner for RV32I Processor Project
# Usage:
#   .\scripts\run_sim.ps1 -Action golden
#   .\scripts\run_sim.ps1 -Action check
#   .\scripts\run_sim.ps1 -Action sim
#   .\scripts\run_sim.ps1 -Action lint
#   .\scripts\run_sim.ps1 -Action synth
#   .\scripts\run_sim.ps1 -Action all
# ============================================================================
param(
    [ValidateSet("assemble", "golden", "check", "sim", "lint", "synth", "plots", "test", "all")]
    [string]$Action = "golden",
    [switch]$OpenWave
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

# Auto-detect portable OSS CAD Suite on Windows if EDA tools are not on global PATH
$OssCandidates = @(
    $env:OSS_CAD_SUITE_DIR,
    "$env:USERPROFILE\tools\oss-cad-suite",
    "C:\oss-cad-suite"
) | Where-Object { $_ -and (Test-Path "$_\bin") }
foreach ($dir in $OssCandidates) {
    $env:PATH = "$dir\bin;$dir\lib;$env:PATH"
    if (-not $env:VERILATOR_ROOT -and (Test-Path "$dir\share\verilator")) {
        $env:VERILATOR_ROOT = "$dir\share\verilator"
    }
    break
}

New-Item -ItemType Directory -Force -Path "simulation", "results", "results/golden_traces", "results/plots" | Out-Null

$Programs = @("isa_test", "hazard_test", "fibonacci", "array_sum", "bubble_sort", "calculator")
$CommonRTL = @(
    "rtl/common/program_counter.v",
    "rtl/common/instruction_memory.v",
    "rtl/common/instruction_decoder.v",
    "rtl/common/register_file.v",
    "rtl/common/immediate_generator.v",
    "rtl/common/alu.v",
    "rtl/common/control_unit.v",
    "rtl/common/branch_comparator.v",
    "rtl/common/data_memory.v",
    "rtl/common/writeback_mux.v"
)
$PipelineRTL = @(
    "rtl/pipeline/if_id_reg.v",
    "rtl/pipeline/id_ex_reg.v",
    "rtl/pipeline/ex_mem_reg.v",
    "rtl/pipeline/mem_wb_reg.v",
    "rtl/pipeline/forwarding_unit.v",
    "rtl/pipeline/hazard_detection_unit.v"
)

function Invoke-Assemble {
    foreach ($p in $Programs) {
        python "scripts/assembler.py" "programs/$p.s" -o "programs/$p.hex"
        if ($LASTEXITCODE -ne 0) { throw "Assembler failed for $p" }
    }
}

function Invoke-Golden {
    Invoke-Assemble
    foreach ($p in $Programs) {
        python "scripts/rv32i_sim.py" "programs/$p.hex" --trace-out "results/golden_traces/$p.trace.txt"
        if ($LASTEXITCODE -ne 0) { throw "Golden simulation failed for $p" }
    }
}

function Invoke-Check {
    python "scripts/check_rtl.py"
    if ($LASTEXITCODE -ne 0) { throw "Static RTL sanity check failed" }
}

function Invoke-Sim {
    if (-not (Get-Command "iverilog" -ErrorAction SilentlyContinue)) {
        Write-Warning "Icarus Verilog (iverilog) is not installed on PATH. Skipping RTL simulation."
        return
    }
    Invoke-Assemble

    & iverilog -g2001 -Wall -Irtl/include -o "simulation/single_cycle.vvp" @CommonRTL "rtl/core/riscv_single_cycle_top.v" "testbench/tb_riscv_single_cycle.v"
    if ($LASTEXITCODE -ne 0) { throw "iverilog compile failed (single-cycle)" }

    & iverilog -g2001 -Wall -Irtl/include -o "simulation/pipeline.vvp" @CommonRTL @PipelineRTL "rtl/core/riscv_pipeline_top.v" "testbench/tb_riscv_pipeline.v"
    if ($LASTEXITCODE -ne 0) { throw "iverilog compile failed (pipeline)" }

    foreach ($p in $Programs) {
        $cycles = if ($p -eq "bubble_sort") { 400 } else { 250 }
        & vvp "simulation/single_cycle.vvp" "+PROG=$p" "+HEX=programs/$p.hex" "+VCD=simulation/sc_$p.vcd" "+TRACE=results/sc_$p.trace.txt" "+CYCLES=$cycles" | Tee-Object -FilePath "results/sc_$p.log"
        if ($LASTEXITCODE -ne 0) { throw "Single-cycle sim failed for $p" }

        $pcycles = if ($p -eq "bubble_sort") { 650 } else { 350 }
        & vvp "simulation/pipeline.vvp" "+PROG=$p" "+HEX=programs/$p.hex" "+VCD=simulation/pipe_$p.vcd" "+TRACE=results/pipe_$p.trace.txt" "+CYCLES=$pcycles" | Tee-Object -FilePath "results/pipe_$p.log"
        if ($LASTEXITCODE -ne 0) { throw "Pipeline sim failed for $p" }
    }

    if ($OpenWave -and (Get-Command "gtkwave" -ErrorAction SilentlyContinue)) {
        Start-Process "gtkwave" -ArgumentList "simulation/pipe_hazard_test.vcd"
    }
}

function Invoke-Lint {
    $verilatorCmd = if (Get-Command "verilator_bin.exe" -ErrorAction SilentlyContinue) {
        "verilator_bin.exe"
    } elseif (Get-Command "verilator" -ErrorAction SilentlyContinue) {
        "verilator"
    } else {
        $null
    }
    if (-not $verilatorCmd) {
        Write-Warning "Verilator is not installed on PATH. Skipping lint."
        return
    }
    & $verilatorCmd --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM -Irtl/include --top-module riscv_single_cycle_top @CommonRTL "rtl/core/riscv_single_cycle_top.v"
    if ($LASTEXITCODE -ne 0) { throw "Verilator lint failed (single-cycle)" }
    & $verilatorCmd --lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM -Irtl/include --top-module riscv_pipeline_top @CommonRTL @PipelineRTL "rtl/core/riscv_pipeline_top.v"
    if ($LASTEXITCODE -ne 0) { throw "Verilator lint failed (pipeline)" }
}

function Invoke-Synth {
    if (-not (Get-Command "yosys" -ErrorAction SilentlyContinue)) {
        Write-Warning "Yosys is not installed on PATH. Skipping synthesis."
        return
    }
    & yosys -s "scripts/synth_yosys.ys"
}

function Invoke-Plots {
    python "scripts/generate_plots.py"
    if ($LASTEXITCODE -ne 0) { throw "Plot generation failed" }
}

function Invoke-Tests {
    python -m pytest -v
    if ($LASTEXITCODE -ne 0) { throw "pytest suite failed" }
}

switch ($Action) {
    "assemble" { Invoke-Assemble }
    "golden"   { Invoke-Golden }
    "check"    { Invoke-Check }
    "sim"      { Invoke-Sim }
    "lint"     { Invoke-Lint }
    "synth"    { Invoke-Synth }
    "plots"    { Invoke-Plots }
    "test"     { Invoke-Tests }
    "all"      { Invoke-Check; Invoke-Golden; Invoke-Sim; Invoke-Lint; Invoke-Synth; Invoke-Plots; Invoke-Tests }
}
