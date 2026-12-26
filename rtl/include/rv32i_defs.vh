// ============================================================================
// File: rv32i_defs.vh
// Description: Shared RV32I opcodes, funct3/funct7 encodings, and internal
//              control signal definitions.
// License: MIT (Copyright (c) 2025 EE-VLSI)
// ============================================================================

`ifndef RV32I_DEFS_VH
`define RV32I_DEFS_VH

// ----------------------------------------------------------------------------
// RV32I Base Opcodes (inst[6:0])
// ----------------------------------------------------------------------------
`define OPCODE_LOAD     7'b0000011
`define OPCODE_MISC_MEM 7'b0001111
`define OPCODE_OP_IMM   7'b0010011
`define OPCODE_AUIPC    7'b0010111
`define OPCODE_STORE    7'b0100011
`define OPCODE_OP       7'b0110011
`define OPCODE_LUI      7'b0110111
`define OPCODE_BRANCH   7'b1100011
`define OPCODE_JALR     7'b1100111
`define OPCODE_JAL      7'b1101111
`define OPCODE_SYSTEM   7'b1110011

// ----------------------------------------------------------------------------
// Immediate Format Selector
// ----------------------------------------------------------------------------
`define IMM_I 3'b000
`define IMM_S 3'b001
`define IMM_B 3'b010
`define IMM_U 3'b011
`define IMM_J 3'b100

// ----------------------------------------------------------------------------
// ALU Operation Selector (4-bit)
// ----------------------------------------------------------------------------
`define ALU_ADD   4'b0000
`define ALU_SUB   4'b0001
`define ALU_SLL   4'b0010
`define ALU_SLT   4'b0011
`define ALU_SLTU  4'b0100
`define ALU_XOR   4'b0101
`define ALU_SRL   4'b0110
`define ALU_SRA   4'b0111
`define ALU_OR    4'b1000
`define ALU_AND   4'b1001
`define ALU_PASSB 4'b1010

// ----------------------------------------------------------------------------
// Writeback Multiplexer Selector (2-bit)
// ----------------------------------------------------------------------------
`define WB_ALU  2'b00
`define WB_MEM  2'b01
`define WB_PC4  2'b10
`define WB_IMM  2'b11

// ----------------------------------------------------------------------------
// Branch funct3 Encodings
// ----------------------------------------------------------------------------
`define BR_BEQ  3'b000
`define BR_BNE  3'b001
`define BR_BLT  3'b100
`define BR_BGE  3'b101
`define BR_BLTU 3'b110
`define BR_BGEU 3'b111

// ----------------------------------------------------------------------------
// Load / Store funct3 Encodings
// ----------------------------------------------------------------------------
`define LS_BYTE  3'b000
`define LS_HALF  3'b001
`define LS_WORD  3'b010
`define LS_BYTEU 3'b100
`define LS_HALFU 3'b101

// ----------------------------------------------------------------------------
// NOP Instruction Encoding (ADDI x0, x0, 0)
// ----------------------------------------------------------------------------
`define RV32I_NOP 32'h0000_0013

`endif // RV32I_DEFS_VH
