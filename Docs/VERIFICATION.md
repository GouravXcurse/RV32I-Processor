# Final Verification Report & Audit Summary

All results below were **actually executed on this Windows host** using free open-source tools (Python 3.13 + portable **OSS CAD Suite 2026-12-26** installed at `%USERPROFILE%\tools\oss-cad-suite`).

---

## 1. Tool Versions Verified

| Tool | Version | Status |
|---|---|---|
| Python | 3.13.0 | Installed & Verified |
| `pytest` | 9.1.1 | Installed & Verified |
| `matplotlib` | 3.11.2 | Installed & Verified |
| Icarus Verilog (`iverilog` / `vvp`) | 14.0 (devel) | Installed & Verified |
| Verilator (`verilator_bin.exe`) | 5.055 devel | Installed & Verified |
| Yosys (`yosys`) | 0.72+120 | Installed & Verified |
| GTKWave (`gtkwave`) | Bundled with OSS CAD Suite | Installed (GUI not launched headlessly) |

---

## 2. Defect Found & Fixed During Engineering Audit

1. **Yosys loop unroll failure in `data_memory.v` (`ERROR: loop variable \i exceeds unroll limit 4000`)**:
   - Guarded simulation-only `$readmemh`/zero-fill `initial` loops in both `rtl/common/data_memory.v` and `rtl/common/instruction_memory.v` with `` `ifndef SYNTHESIS ... `endif `` and passed `-DSYNTHESIS` in `scripts/synth_yosys.ys`.
2. **Width alignment in `rtl/common/data_memory.v`**:
   - Pre-computed `ADDR_WIDTH`-bit `addr_p1`, `addr_p2`, and `addr_p3` wires instead of adding 32-bit integer literals to `base_addr`, keeping Verilator 5.055 `-Wall` completely clean.
3. **Windows OSS CAD Suite Verilator invocation (`0xC000007B` / missing `VERILATOR_ROOT`)**:
   - Updated `scripts/run_sim.ps1` to auto-detect `%USERPROFILE%\tools\oss-cad-suite`, set `VERILATOR_ROOT`, and invoke `verilator_bin.exe`.
4. **Plot parser encoding & Yosys 0.72 format (`scripts/generate_plots.py`)**:
   - Added UTF-16LE/UTF-8 auto-decoding for PowerShell `Tee-Object` logs and updated Yosys parser for the Yosys 0.72 `=== design hierarchy ===` table format.

---

## 3. Passed Checks & Real Metrics

### A. Static & Automated Test Suite (`pytest -v`)
- **Result:** `20 passed in 1.26s` (0 failed, 0 skipped)
- Covers: `x0` immutability, negative immediates & shifts, signed/unsigned comparisons, byte/half/word loads & stores, `JALR` LSB clearing, assembler error rejection, all 6 golden ISA simulations, static RTL sanity check, and all 6 live Icarus Verilog simulations (both cores).

### B. Icarus Verilog 14.0 RTL Simulation (12/12 PASSED)

| Program | Single-Cycle | 5-Stage Pipeline | Pipeline Stalls | Pipeline Flushes* | Forwarding Events |
|---|---|---|---:|---:|---:|
| `isa_test` | **PASS (0 errors)** | **PASS (0 errors)** | 3 | 93 | 35 |
| `hazard_test` | **PASS (0 errors)** | **PASS (0 errors)** | 3 | 105 | 16 |
| `fibonacci` | **PASS (0 errors)** | **PASS (0 errors)** | 0 | 83 | 14 |
| `array_sum` | **PASS (0 errors)** | **PASS (0 errors)** | 6 | 99 | 13 |
| `bubble_sort` | **PASS (0 errors)** | **PASS (0 errors)** | 15 | 164 | 32 |
| `calculator` | **PASS (0 errors)** | **PASS (0 errors)** | 0 | 109 | 11 |

*\*Note: Each program ends in an infinite `j halt` loop, so flush counts include repeated self-jump flushes after the program completes up to `max_cycles`.*

### C. Verilator 5.055 Lint (`--lint-only -Wall -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM`)
- `riscv_single_cycle_top`: **PASS (exit 0, 0 errors, 0 warnings)**
- `riscv_pipeline_top`: **PASS (exit 0, 0 errors, 0 warnings)**

### D. Yosys 0.72+120 Generic Synthesis (`memory -nomap`, tech-independent)

| Metric | Single-Cycle Core | 5-Stage Pipeline Core |
|---|---:|---:|
| Wires | 268 | 484 |
| Wire Bits | 2,672 | 5,153 |
| Generic Cells | 176 | 271 |
| Flip-Flop Cells (`$sdff` / `$sdffe`) | 1 (`$sdffe`) | 46 (`42 $sdff + 4 $sdffe`) |
| Memories (`$mem_v2`) | 2 (IMEM + DMEM) | 2 (IMEM + DMEM) |
| Submodules | 10 | 16 |

Full Yosys logs are saved in `results/synth_single_cycle_stat.txt` and `results/synth_pipeline_stat.txt`.

### E. Generated Real Artifacts & Plots
- **VCD Waveforms:** `simulation/sc_*.vcd` and `simulation/pipe_*.vcd` (12 files)
- **Simulation Logs & Instruction Traces:** `results/sc_*.log`, `results/pipe_*.log`, `results/*_*.trace.txt`, `results/golden_traces/*.trace.txt`
- **Visualizations:**
  - `results/plots/hazard_waveform.png` (parsed directly from `simulation/pipe_hazard_test.vcd`)
  - `results/plots/pipeline_stats.png` (parsed directly from `results/pipe_*.log`)
  - `results/plots/synthesis_comparison.png` (parsed directly from `results/synth_*_stat.txt`)

---

## 4. Untested / Known Limitations

1. **No CSR / Trap / Interrupt controller**: `ECALL`, `EBREAK`, and `FENCE` decode safely as NOPs.
2. **No branch prediction**: Branches/jumps resolve in EX stage (2-cycle flush penalty in the pipeline core).
3. **Conservative load-use stall check**: `hazard_detection_unit.v` checks `id_ex_rd == if_id_rs1 || id_ex_rd == if_id_rs2` without gating on read masks (functionally safe, occasional extra bubble).
4. **No FPGA place-and-route or STA ($F_{\max}$, LUT/BRAM counts)**: Yosys synthesis above is tech-independent generic cell statistics (`memory -nomap`).
5. **GTKWave interactive GUI**: Not launched in this headless session (open locally via `.\scripts\run_sim.ps1 -Action sim -OpenWave`).
6. **Non-fatal simulation warnings**: Icarus Verilog reports `Some modules have no timescale` and `$readmemh: Not enough words in the file for the requested range [0:1023]` (expected, since unused IMEM entries are pre-filled with NOPs).
7. **GitHub Actions CI**: Workflow file `.github/workflows/rv32i-ci.yml` is written and ready, not yet pushed or executed on GitHub.
8. **Third-party PDF redistribution**: See `Docs/REDISTRIBUTION_RIGHTS.md` (`rvbook.pdf` is All Rights Reserved; `paper1.pdf` restricts redistribution).
