// ============================================================================
// Module: control_unit
// Description: Main instruction decoder and ALU control unit for the full
//              RV32I base integer instruction set.
//              FENCE and ECALL/EBREAK decode cleanly as safe NOPs (no state
//              corruption); the testbench detects EBREAK/ECALL if needed.
// ============================================================================

`include "rv32i_defs.vh"

module control_unit (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg        reg_write,
    output reg        mem_read,
    output reg        mem_write,
    output reg        branch,
    output reg        jump,
    output reg        jalr,
    output reg        alu_src_a_pc,
    output reg        alu_src_b_imm,
    output reg  [1:0] wb_sel,
    output reg  [2:0] imm_sel,
    output reg  [3:0] alu_op,
    output reg        illegal_inst
);

    always @(*) begin
        // Safe defaults
        reg_write     = 1'b0;
        mem_read      = 1'b0;
        mem_write     = 1'b0;
        branch        = 1'b0;
        jump          = 1'b0;
        jalr          = 1'b0;
        alu_src_a_pc  = 1'b0;
        alu_src_b_imm = 1'b0;
        wb_sel        = `WB_ALU;
        imm_sel       = `IMM_I;
        alu_op        = `ALU_ADD;
        illegal_inst  = 1'b0;

        case (opcode)
            `OPCODE_LUI: begin
                reg_write     = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_IMM;
                imm_sel       = `IMM_U;
                alu_op        = `ALU_PASSB;
            end

            `OPCODE_AUIPC: begin
                reg_write     = 1'b1;
                alu_src_a_pc  = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_ALU;
                imm_sel       = `IMM_U;
                alu_op        = `ALU_ADD;
            end

            `OPCODE_JAL: begin
                reg_write     = 1'b1;
                jump          = 1'b1;
                alu_src_a_pc  = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_PC4;
                imm_sel       = `IMM_J;
                alu_op        = `ALU_ADD;
            end

            `OPCODE_JALR: begin
                reg_write     = 1'b1;
                jump          = 1'b1;
                jalr          = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_PC4;
                imm_sel       = `IMM_I;
                alu_op        = `ALU_ADD;
                if (funct3 != 3'b000) illegal_inst = 1'b1;
            end

            `OPCODE_BRANCH: begin
                branch  = 1'b1;
                imm_sel = `IMM_B;
                alu_op  = `ALU_SUB;
                case (funct3)
                    `BR_BEQ, `BR_BNE, `BR_BLT, `BR_BGE, `BR_BLTU, `BR_BGEU: ;
                    default: illegal_inst = 1'b1;
                endcase
            end

            `OPCODE_LOAD: begin
                reg_write     = 1'b1;
                mem_read      = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_MEM;
                imm_sel       = `IMM_I;
                alu_op        = `ALU_ADD;
                case (funct3)
                    `LS_BYTE, `LS_HALF, `LS_WORD, `LS_BYTEU, `LS_HALFU: ;
                    default: illegal_inst = 1'b1;
                endcase
            end

            `OPCODE_STORE: begin
                mem_write     = 1'b1;
                alu_src_b_imm = 1'b1;
                imm_sel       = `IMM_S;
                alu_op        = `ALU_ADD;
                case (funct3)
                    `LS_BYTE, `LS_HALF, `LS_WORD: ;
                    default: illegal_inst = 1'b1;
                endcase
            end

            `OPCODE_OP_IMM: begin
                reg_write     = 1'b1;
                alu_src_b_imm = 1'b1;
                wb_sel        = `WB_ALU;
                imm_sel       = `IMM_I;
                case (funct3)
                    3'b000: alu_op = `ALU_ADD;  // ADDI
                    3'b010: alu_op = `ALU_SLT;  // SLTI
                    3'b011: alu_op = `ALU_SLTU; // SLTIU
                    3'b100: alu_op = `ALU_XOR;  // XORI
                    3'b110: alu_op = `ALU_OR;   // ORI
                    3'b111: alu_op = `ALU_AND;  // ANDI
                    3'b001: begin               // SLLI
                        alu_op = `ALU_SLL;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b101: begin               // SRLI / SRAI
                        if (funct7 == 7'b0000000)      alu_op = `ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA;
                        else                           illegal_inst = 1'b1;
                    end
                endcase
            end

            `OPCODE_OP: begin
                reg_write = 1'b1;
                wb_sel    = `WB_ALU;
                case (funct3)
                    3'b000: begin
                        if (funct7 == 7'b0000000)      alu_op = `ALU_ADD; // ADD
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SUB; // SUB
                        else                           illegal_inst = 1'b1;
                    end
                    3'b001: begin
                        alu_op = `ALU_SLL;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b010: begin
                        alu_op = `ALU_SLT;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b011: begin
                        alu_op = `ALU_SLTU;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b100: begin
                        alu_op = `ALU_XOR;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000)      alu_op = `ALU_SRL; // SRL
                        else if (funct7 == 7'b0100000) alu_op = `ALU_SRA; // SRA
                        else                           illegal_inst = 1'b1;
                    end
                    3'b110: begin
                        alu_op = `ALU_OR;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                    3'b111: begin
                        alu_op = `ALU_AND;
                        if (funct7 != 7'b0000000) illegal_inst = 1'b1;
                    end
                endcase
            end

            `OPCODE_MISC_MEM: begin
                // FENCE behaves as NOP in single-core in-order implementation
            end

            `OPCODE_SYSTEM: begin
                // ECALL / EBREAK treated as no-op in core datapath; no CSR unit
            end

            default: begin
                illegal_inst = 1'b1;
            end
        endcase
    end

endmodule
