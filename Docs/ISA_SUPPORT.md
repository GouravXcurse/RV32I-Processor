# RV32I Instruction Set Support

This table documents every instruction implemented in `rtl/common/control_unit.v`, `rtl/common/alu.v`, `rtl/common/branch_comparator.v`, and `rtl/common/data_memory.v`.

| Category | Mnemonic | Format | Opcode (`inst[6:0]`) | `funct3` | `funct7` | Status |
|---|---|---|---|---|---|---|
| Upper Imm | `LUI` | U | `0110111` | — | — | Implemented |
| Upper Imm | `AUIPC` | U | `0010111` | — | — | Implemented |
| Jump | `JAL` | J | `1101111` | — | — | Implemented |
| Jump | `JALR` | I | `1100111` | `000` | — | Implemented (clears target LSB) |
| Branch | `BEQ` | B | `1100011` | `000` | — | Implemented |
| Branch | `BNE` | B | `1100011` | `001` | — | Implemented |
| Branch | `BLT` | B | `1100011` | `100` | — | Implemented (signed) |
| Branch | `BGE` | B | `1100011` | `101` | — | Implemented (signed) |
| Branch | `BLTU` | B | `1100011` | `110` | — | Implemented (unsigned) |
| Branch | `BGEU` | B | `1100011` | `111` | — | Implemented (unsigned) |
| Load | `LB` | I | `0000011` | `000` | — | Implemented (sign-ext byte) |
| Load | `LH` | I | `0000011` | `001` | — | Implemented (sign-ext half) |
| Load | `LW` | I | `0000011` | `010` | — | Implemented (word) |
| Load | `LBU` | I | `0000011` | `100` | — | Implemented (zero-ext byte) |
| Load | `LHU` | I | `0000011` | `101` | — | Implemented (zero-ext half) |
| Store | `SB` | S | `0100011` | `000` | — | Implemented (byte) |
| Store | `SH` | S | `0100011` | `001` | — | Implemented (half) |
| Store | `SW` | S | `0100011` | `010` | — | Implemented (word) |
| ALU-Imm | `ADDI` | I | `0010011` | `000` | — | Implemented |
| ALU-Imm | `SLTI` | I | `0010011` | `010` | — | Implemented (signed) |
| ALU-Imm | `SLTIU` | I | `0010011` | `011` | — | Implemented (unsigned) |
| ALU-Imm | `XORI` | I | `0010011` | `100` | — | Implemented |
| ALU-Imm | `ORI` | I | `0010011` | `110` | — | Implemented |
| ALU-Imm | `ANDI` | I | `0010011` | `111` | — | Implemented |
| Shift-Imm | `SLLI` | I | `0010011` | `001` | `0000000` | Implemented |
| Shift-Imm | `SRLI` | I | `0010011` | `101` | `0000000` | Implemented |
| Shift-Imm | `SRAI` | I | `0010011` | `101` | `0100000` | Implemented |
| ALU-Reg | `ADD` | R | `0110011` | `000` | `0000000` | Implemented |
| ALU-Reg | `SUB` | R | `0110011` | `000` | `0100000` | Implemented |
| ALU-Reg | `SLL` | R | `0110011` | `001` | `0000000` | Implemented |
| ALU-Reg | `SLT` | R | `0110011` | `010` | `0000000` | Implemented (signed) |
| ALU-Reg | `SLTU` | R | `0110011` | `011` | `0000000` | Implemented (unsigned) |
| ALU-Reg | `XOR` | R | `0110011` | `100` | `0000000` | Implemented |
| ALU-Reg | `SRL` | R | `0110011` | `101` | `0000000` | Implemented |
| ALU-Reg | `SRA` | R | `0110011` | `101` | `0100000` | Implemented |
| ALU-Reg | `OR` | R | `0110011` | `110` | `0000000` | Implemented |
| ALU-Reg | `AND` | R | `0110011` | `111` | `0000000` | Implemented |
| Memory Order | `FENCE` | I | `0001111` | `000` | — | Decoded as NOP (in-order single core) |
| System | `ECALL` / `EBREAK` | I | `1110011` | `000` | — | Decoded as NOP (no CSR/trap unit) |

## Not Implemented (Out of RV32I Scope or Deferred)

- **Zicsr** (`CSRRW`, `CSRRS`, `CSRRC`, `CSRRWI`, `CSRRSI`, `CSRRCI`) and **Privileged Mode / Trap Handling**
- **RV32M** (multiply/divide/remainder), **RV32A** (atomics), **RV32F/D** (floating point), **RV32C** (compressed 16-bit)
- **Misaligned memory traps** (little-endian byte-level accesses work across byte boundaries within `DEPTH_BYTES`, without raising an exception)
