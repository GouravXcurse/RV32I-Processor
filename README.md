# Custom 32-Bit RISC-V (RV32I) Processor

[Interactive case study](https://gouravxcurse-portfolio.vercel.app/projects/rv32i-processor) · [MIT license](LICENSE) · [Project history](CONTRIBUTIONS.md)

Simulation-based project. Upstream credit goes to EE-VLSI (2025). This edition contains source, simulation artifacts and documentation. Historical notes may refer to omitted workflows or reference material.

<img width="1029" height="610" alt="architecture" src="Docs/architecture.png" />

Modular, synthesizable **32-bit RISC-V (RV32I)** processor implemented in Verilog-2001 with **both a single-cycle core and a 5-stage pipelined core** (forwarding, load-use hazard detection, stalling, and branch flushing), plus a two-pass Python assembler, golden RV32I ISA reference simulator, self-checking Verilog testbenches, and documentation.

---

## Implemented Cores

| Core | Top Module | Features |
|---|---|---|
| **Single-Cycle RV32I** | `rtl/core/riscv_single_cycle_top.v` | Educational RV32I integer datapath and control; single-cycle execution |
| **5-Stage Pipelined RV32I** | `rtl/core/riscv_pipeline_top.v` | `IF → ID → EX → MEM → WB`, EX/MEM & MEM/WB forwarding, WB→ID bypass, load-use stall, EX-stage branch/jump flush |

---

## Repository Structure

```text
├── rtl/
│   ├── include/rv32i_defs.vh          # Opcodes, funct3/funct7, ALU & WB selectors
│   ├── common/                        # Shared modular RV32I building blocks
│   ├── pipeline/                      # Pipeline registers, forwarding & hazard units
│   └── core/                          # Single-cycle & 5-stage pipelined top modules
├── testbench/
│   ├── tb_riscv_single_cycle.v        # Self-checking TB (single-cycle)
│   └── tb_riscv_pipeline.v            # Self-checking TB (pipeline + hazard counters)
├── programs/                          # Assembly sources (.s) & assembled hex (.hex)
│   ├── isa_test.s / .hex              # x0, neg imm, signed/unsigned cmp, loads/stores, branches, jal/jalr
│   ├── hazard_test.s / .hex           # EX/MEM fwd, MEM/WB fwd, load-use stall, branch flush
│   ├── fibonacci.s / .hex             # First 12 Fibonacci numbers
│   ├── array_sum.s / .hex             # Signed array summation
│   ├── bubble_sort.s / .hex           # In-place signed Bubble Sort
│   └── calculator.s / .hex            # Arithmetic, bitwise, shift, and compare operations
├── scripts/
│   ├── assembler.py                   # Two-pass RV32I Python assembler
│   ├── rv32i_sim.py                   # Golden RV32I ISA reference simulator
│   ├── check_rtl.py                   # Lightweight static Verilog sanity checker
│   ├── synth_yosys.ys                 # Yosys synthesis & cell-stat script
│   ├── run_sim.ps1                    # Windows PowerShell runner
│   └── run_sim.sh                     # POSIX shell runner (Linux/WSL/CI)
├── Docs/
│   ├── ARCHITECTURE.md                # Diagrams & pipeline timing diagrams
│   ├── ISA_SUPPORT.md                 # Full RV32I instruction table
│   ├── VERIFICATION.md                # Methodology, executed results & limitations
│   └── REDISTRIBUTION_RIGHTS.md       # Third-party reference PDF license audit
├── simulation/                        # Generated VCD waveforms & .vvp binaries
├── results/                           # Simulation logs, traces, golden_traces/, synth stats
├── Makefile                           # Standard make targets
└── LICENSE                            # Original MIT License (Copyright (c) 2025 EE-VLSI)
```

---

## Quick Start

### Windows PowerShell
```powershell
.\scripts\run_sim.ps1 -Action check    # Static RTL sanity check
.\scripts\run_sim.ps1 -Action golden   # Assemble programs & run golden RV32I simulator
.\scripts\run_sim.ps1 -Action sim      # Run Icarus Verilog testbenches (requires iverilog)
.\scripts\run_sim.ps1 -Action lint     # Lint with Verilator (requires verilator)
.\scripts\run_sim.ps1 -Action synth    # Synthesize with Yosys (requires yosys)
.\scripts\run_sim.ps1 -Action all -OpenWave
```

### Linux / WSL / macOS
```bash
make check
make golden
make sim
make lint
make synth
make wave
```

---

## Supplied verification results (previous Windows run)

All 23 local pytest checks passed, including Icarus Verilog simulations of six programs on each core. Yosys reported 176 and 271 generic cells. See [the release audit](AUDIT_REPORT.md) for the archived Verilator runs.

| Core | Verilator 5.055 Lint | Icarus Verilog 14.0 | Yosys Generic Cells | Yosys Wires |
|---|---|---|---|---|
| **Single-Cycle RV32I** | **PASS (0 warnings)** | **6/6 PASS** | 176 | 268 |
| **5-Stage Pipelined RV32I** | **PASS (0 warnings)** | **6/6 PASS** | 271 | 484 |

### Real Simulation Waveform (`simulation/pipe_hazard_test.vcd`)
![Pipeline Hazard Waveform](results/plots/hazard_waveform.png)

### Pipeline Hazard & Forwarding Statistics (`results/pipe_*.log`)
![Pipeline Stats](results/plots/pipeline_stats.png)

### Yosys Synthesis Comparison (`results/synth_*_stat.txt`)
![Synthesis Comparison](results/plots/synthesis_comparison.png)

---

## License & Attribution

This project preserves the original **MIT License** (`Copyright (c) 2025 EE-VLSI`). See [LICENSE](LICENSE) for full terms.
See [CONTRIBUTIONS.md](CONTRIBUTIONS.md) for the breakdown of original vs. newly engineered work, and [Docs/REDISTRIBUTION_RIGHTS.md](Docs/REDISTRIBUTION_RIGHTS.md) for third-party reference PDFs.

## Independent release audit

See [AUDIT_REPORT.md](AUDIT_REPORT.md) for current test results, corrections, cleanup and remaining verification limits. Earlier reports describe the supplied implementation and are retained for provenance.
