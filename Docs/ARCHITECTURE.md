# RV32I Processor Architecture

This project implements two modular, synthesizable **32-bit RISC-V (RV32I)** cores in Verilog-2001, sharing a common set of datapath and control building blocks:

1. **Single-Cycle Core** (`rtl/core/riscv_single_cycle_top.v`)
2. **Five-Stage Pipelined Core** (`rtl/core/riscv_pipeline_top.v`)

---

## 1. Single-Cycle Architecture

Every instruction executes completely within one clock cycle (CPI = 1.0, longest critical path through IMEM → RegFile → ALU → DMEM → WB Mux).

```mermaid
flowchart LR
    PC["Program Counter"] --> IMEM["Instruction Memory"]
    PC --> ADD4["PC + 4"]
    IMEM --> DEC["Instruction Decoder"]
    IMEM --> IMM["Immediate Generator"]
    DEC --> CTRL["Control Unit"]
    DEC --> RF["Register File (32x32)"]
    RF --> BR["Branch Comparator"]
    RF --> ALU["ALU (32-bit)"]
    IMM --> ALU
    PC --> ALU
    ALU --> DMEM["Data Memory (Byte-Addr)"]
    DMEM --> WBMUX["Writeback Mux"]
    ALU --> WBMUX
    ADD4 --> WBMUX
    IMM --> WBMUX
    WBMUX --> RF
    BR --> PCMUX["Next PC Mux"]
    ADD4 --> PCMUX
    ALU --> PCMUX
    PCMUX --> PC
```

### Shared RTL Modules (`rtl/common/`)

| Module | File | Role |
|---|---|---|
| Program Counter | `program_counter.v` | Synchronous 32-bit PC with active-high reset and stall enable |
| Instruction Memory | `instruction_memory.v` | Parameterized word-addressed ROM loaded via `$readmemh` |
| Instruction Decoder | `instruction_decoder.v` | Combinational extractor for `opcode`, `rd`, `rs1`, `rs2`, `funct3`, `funct7` |
| Register File | `register_file.v` | 32×32-bit register file, `x0` hardwired to 0, optional `INTERNAL_BYPASS` |
| Immediate Generator | `immediate_generator.v` | Sign-extended I, S, B, U, and J immediate formats |
| ALU | `alu.v` | `ADD`, `SUB`, `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND`, `PASSB` |
| Control Unit | `control_unit.v` | Main & ALU control decoder + illegal instruction flag |
| Branch Comparator | `branch_comparator.v` | `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU` |
| Data Memory | `data_memory.v` | Little-endian byte-addressable RAM (`LB/LH/LW/LBU/LHU/SB/SH/SW`) |
| Writeback Mux | `writeback_mux.v` | Selects `ALU`, `MEM`, `PC+4` (`JAL/JALR`), or `IMM` (`LUI`) |

---

## 2. Five-Stage Pipelined Architecture

Matches the stage structure of the original `Docs/architecture.png`:
**IF → ID → EX → MEM → WB**, separated by synchronous pipeline registers (`if_id_reg.v`, `id_ex_reg.v`, `ex_mem_reg.v`, `mem_wb_reg.v`).

```mermaid
flowchart LR
    IF["IF Stage (PC + IMEM)"] --> IFID["IF/ID Reg"]
    IFID --> ID["ID Stage (Decode + RF + ImmGen)"]
    ID --> IDEX["ID/EX Reg"]
    IDEX --> EX["EX Stage (Fwd + Branch + ALU)"]
    EX --> EXMEM["EX/MEM Reg"]
    EXMEM --> MEM["MEM Stage (DMEM)"]
    MEM --> MEMWB["MEM/WB Reg"]
    MEMWB --> WB["WB Stage (Writeback Mux)"]
    EXMEM -. "EX/MEM Forward" .-> EX
    MEMWB -. "MEM/WB Forward" .-> EX
    WB -. "Writeback / Bypass" .-> ID
    EX -. "Redirect + Flush" .-> IFID
    EX -. "Redirect / Stall Flush" .-> IDEX
```

### Hazard Handling Details

1. **Data Forwarding (`forwarding_unit.v`)**:
   - **EX/MEM → EX** (`2'b10`): Highest priority; forwards ALU result, `PC+4` (for `JAL`/`JALR`), or U-type immediate (for `LUI`). Never forwards `x0` or an unready load.
   - **MEM/WB → EX** (`2'b01`): Forwards final writeback data from MEM/WB.
   - Applied **before** the ALU source A/B muxes and fed to both the Branch Comparator and the `SW`/`SH`/`SB` store-data path.
2. **WB → ID Internal Bypass (`register_file.v` with `INTERNAL_BYPASS=1`)**:
   - Resolves distance-3 RAW hazards when an instruction in ID reads a register being written in WB on the same clock edge.
3. **Load-Use Stall (`hazard_detection_unit.v`)**:
   - Detects `id_ex_mem_read && (id_ex_rd != 0) && ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2))`.
   - Freezes `PC` and `IF/ID` for 1 cycle and flushes `ID/EX` (inserting a NOP bubble).
4. **Control Hazard Flush (`hazard_detection_unit.v`)**:
   - Branches, `JAL`, and `JALR` resolve in the **EX** stage.
   - On a redirect (`ex_jump || (ex_branch && ex_branch_taken)`), both `IF/ID` and `ID/EX` are flushed (2-cycle branch penalty) and `PC` is redirected to the target address.

---

## 3. Pipeline Timing Diagrams

### A. EX-to-EX Forwarding (0 stall cycles)

```text
Cycle:          1     2     3     4     5     6
ADD x1,x2,x3   [IF]  [ID]  [EX]  [MEM] [WB]
SUB x4,x1,x5         [IF]  [ID]  [EX*] [MEM] [WB]
                                  ^-- forwarded from EX/MEM (x1)
```

### B. Load-Use Hazard (1 stall cycle + MEM/WB forward)

```text
Cycle:          1     2     3     4     5     6     7
LW  x1,0(x2)   [IF]  [ID]  [EX]  [MEM] [WB]
ADD x3,x1,x4         [IF]  [ID]  [---] [EX*] [MEM] [WB]
                           stall  bubble ^-- forwarded from MEM/WB (x1)
```

### C. Taken Branch in EX (2-cycle flush penalty)

```text
Cycle:          1     2     3     4     5     6     7
BEQ x1,x2,tgt  [IF]  [ID]  [EX!] [MEM] [WB]
wrong_inst_1         [IF]  [ID]  [FLS]
wrong_inst_2               [IF]  [FLS]
tgt_inst                         [IF]  [ID]  [EX]  [MEM] [WB]
```
