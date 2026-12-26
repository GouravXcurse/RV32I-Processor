# Contributions & Engineering Changelog

## Original Repository Baseline (`Copyright (c) 2025 EE-VLSI`)

The original `RISC-V-main` repository provided:
- MIT License (`LICENSE`, `Copyright (c) 2025 EE-VLSI`)
- High-level project overview (`README.md`)
- Architecture diagram (`Docs/architecture.png`) showing a 5-stage RV32I pipeline
- Educational reference documents (`Docs/ALU_Units_and_Modules (1).pdf`, `Docs/RV32I Instruction Set.docx`, `Docs/model_riscv_simple.docx`)
- Reference specifications and papers (`References/`)

At baseline, the repository contained **no Verilog RTL source files, no testbenches, no assembly programs, no simulation scripts, and no CI workflows**.

---

## Newly Added Engineering Implementation & Audit Improvements

All original author credits, `LICENSE`, `Docs/`, and `References/` have been preserved verbatim. The following engineering components were designed, implemented, audited, and verified from scratch under the same MIT license:

### 1. Synthesizable RV32I RTL (`rtl/`)
- Shared definitions header (`rtl/include/rv32i_defs.vh`)
- 10 modular datapath/control components (`rtl/common/`):
  - `program_counter.v`, `instruction_memory.v`, `instruction_decoder.v`, `register_file.v` (with `x0` hardwiring and optional `INTERNAL_BYPASS`), `immediate_generator.v`, `alu.v`, `control_unit.v`, `branch_comparator.v`, `data_memory.v` (little-endian byte-addressable with sign/zero extension), `writeback_mux.v`
- 6 pipeline infrastructure modules (`rtl/pipeline/`):
  - `if_id_reg.v`, `id_ex_reg.v`, `ex_mem_reg.v`, `mem_wb_reg.v`, `forwarding_unit.v`, `hazard_detection_unit.v`
- 2 complete top-level cores (`rtl/core/`):
  - `riscv_single_cycle_top.v` (single-cycle RV32I core)
  - `riscv_pipeline_top.v` (5-stage pipelined RV32I core with EX/MEM & MEM/WB forwarding, WB→ID bypass, load-use stall, and EX-stage branch/jump flush)

### 2. Verification & Tooling Infrastructure
- Self-checking Verilog testbenches (`testbench/tb_riscv_single_cycle.v`, `testbench/tb_riscv_pipeline.v`) supporting runtime `+PROG`, `+HEX`, `+VCD`, `+TRACE`, and `+CYCLES` plusargs
- Two-pass RV32I Python assembler (`scripts/assembler.py`)
- Golden RV32I ISA reference simulator (`scripts/rv32i_sim.py`)
- Automated `pytest` verification suite (`tests/test_rv32i.py`)
- Real waveform & synthesis visualization generator (`scripts/generate_plots.py`)
- Static RTL sanity checker (`scripts/check_rtl.py`)
- Yosys synthesis script (`scripts/synth_yosys.ys`)
- Windows PowerShell runner (`scripts/run_sim.ps1`) with automatic OSS CAD Suite discovery
- POSIX shell runner (`scripts/run_sim.sh`), `Makefile`, and GitHub Actions CI (`.github/workflows/rv32i-ci.yml`)

### 3. Sample & Stress-Test Programs (`programs/`)
- `isa_test.s` / `.hex` — comprehensive RV32I ISA verification (`x0`, negative immediates, signed/unsigned compares, shifts, byte/half/word loads & stores, all 6 branches, `JAL`/`JALR`, `LUI`/`AUIPC`)
- `hazard_test.s` / `.hex` — pipeline hazard stress test (EX→EX, MEM→EX, load-use stall, store-data forwarding, `LUI` forwarding, branch flush, `JAL`/`JALR`)
- `fibonacci.s` / `.hex`, `array_sum.s` / `.hex`, `bubble_sort.s` / `.hex`, `calculator.s` / `.hex`

### 4. Technical Documentation
- `docs/ARCHITECTURE.md` — architecture & pipeline timing diagrams
- `docs/ISA_SUPPORT.md` — full RV32I instruction table
- `docs/VERIFICATION.md` — verification methodology, tool status & known limitations
- `docs/REDISTRIBUTION_RIGHTS.md` — license audit of third-party reference PDFs
- `INTERVIEW_PREPARATION.md` — 30 technical Q&As tied directly to this RTL implementation
- `CONTRIBUTIONS.md` — this attribution and changelog document

## Release audit (2026-12-26)

See [AUDIT_REPORT.md](AUDIT_REPORT.md) for additional corrections and independent verification. Original copyright and upstream attribution remain unchanged.
