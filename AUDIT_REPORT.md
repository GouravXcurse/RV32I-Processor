# Independent release audit — 26 December 2026

## Verified in the Linux audit environment

| Check | Result |
|---|---|
| Python assembler and reference CPU tests plus RTL static check | 17 passed |
| Existing Icarus-specific pytest cases | 6 skipped (Icarus unavailable) |
| Verilator 5.054 core lint (both tops) | 2 passed |
| Verilator timed self-checking RTL simulations | 12/12 passed (six programs on each core) |
| Yosys 0.72 generic synthesis | Both cores passed |
| Original MIT license preservation | Verified |

The 12 independently executed RTL tests use the submitted testbenches and assertions. Logs are in `results/independent/`. A new pipeline hazard waveform is in `simulation/verilator-pipeline-hazard_test.vcd`. Yosys statistics were regenerated in `results/synth_*_stat.txt`. Previous Windows run logs and images are retained as supplied historical evidence, rather than counted as newly executed tests.

## Changes

- Reject integer overflow for U-type and `li` assembly operands; added three regression cases.
- Removed a machine-specific username from test and document paths.
- Icarus pytest tests now build the missing test binaries automatically instead of skipping until a manual build.
- Added a timed Verilator test runner (`bash scripts/run_verilator.sh`), gitignore, and this report.
- Removed bundled third-party reference PDFs and generated Windows VVP executables. The license and original credit remain intact.

## Limitations

This is an educational RV32I implementation, not a certified ISA-compliant CPU: ECALL/EBREAK are NOPs, traps and privileged mode are absent. Icarus-specific execution, physical FPGA timing, hardware and formal compliance were not independently tested. Testbench builds allow warnings (e.g. differing timescales); strict lint of both core tops passed. Generic synthesis statistics are not a physical area/timing report.

Reproduce using `python -m pytest -q`, `bash scripts/run_verilator.sh`, and `yosys -s scripts/synth_yosys.ys`. For the Python-packaged Verilator fallback install `verilator` with pip; for WASM Yosys install `yowasp-yosys` and run `yowasp-yosys -s scripts/synth_yosys.ys`.
