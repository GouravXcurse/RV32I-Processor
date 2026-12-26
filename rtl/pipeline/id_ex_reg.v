// ============================================================================
// Module: id_ex_reg
// Description: ID/EX pipeline register carrying decoded control signals,
//              register operands, immediate, PC, and register indices.
//              Flush clears all side-effecting control signals (inserts bubble).
// ============================================================================

`include "rv32i_defs.vh"

module id_ex_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        flush,
    // Data inputs
    input  wire [31:0] id_pc,
    input  wire [31:0] id_pc_plus4,
    input  wire [31:0] id_inst,
    input  wire [31:0] id_rs1_data,
    input  wire [31:0] id_rs2_data,
    input  wire [31:0] id_imm,
    input  wire [4:0]  id_rs1,
    input  wire [4:0]  id_rs2,
    input  wire [4:0]  id_rd,
    input  wire [2:0]  id_funct3,
    // Control inputs
    input  wire        id_reg_write,
    input  wire        id_mem_read,
    input  wire        id_mem_write,
    input  wire        id_branch,
    input  wire        id_jump,
    input  wire        id_jalr,
    input  wire        id_alu_src_a_pc,
    input  wire        id_alu_src_b_imm,
    input  wire [1:0]  id_wb_sel,
    input  wire [3:0]  id_alu_op,
    input  wire        id_illegal_inst,
    // Data outputs
    output reg  [31:0] ex_pc,
    output reg  [31:0] ex_pc_plus4,
    output reg  [31:0] ex_inst,
    output reg  [31:0] ex_rs1_data,
    output reg  [31:0] ex_rs2_data,
    output reg  [31:0] ex_imm,
    output reg  [4:0]  ex_rs1,
    output reg  [4:0]  ex_rs2,
    output reg  [4:0]  ex_rd,
    output reg  [2:0]  ex_funct3,
    // Control outputs
    output reg         ex_reg_write,
    output reg         ex_mem_read,
    output reg         ex_mem_write,
    output reg         ex_branch,
    output reg         ex_jump,
    output reg         ex_jalr,
    output reg         ex_alu_src_a_pc,
    output reg         ex_alu_src_b_imm,
    output reg  [1:0]  ex_wb_sel,
    output reg  [3:0]  ex_alu_op,
    output reg         ex_illegal_inst
);

    always @(posedge clk) begin
        if (rst || flush) begin
            ex_pc            <= 32'h0000_0000;
            ex_pc_plus4      <= 32'h0000_0000;
            ex_inst          <= `RV32I_NOP;
            ex_rs1_data      <= 32'h0000_0000;
            ex_rs2_data      <= 32'h0000_0000;
            ex_imm           <= 32'h0000_0000;
            ex_rs1           <= 5'd0;
            ex_rs2           <= 5'd0;
            ex_rd            <= 5'd0;
            ex_funct3        <= 3'd0;
            ex_reg_write     <= 1'b0;
            ex_mem_read      <= 1'b0;
            ex_mem_write     <= 1'b0;
            ex_branch        <= 1'b0;
            ex_jump          <= 1'b0;
            ex_jalr          <= 1'b0;
            ex_alu_src_a_pc  <= 1'b0;
            ex_alu_src_b_imm <= 1'b0;
            ex_wb_sel        <= `WB_ALU;
            ex_alu_op        <= `ALU_ADD;
            ex_illegal_inst  <= 1'b0;
        end else begin
            ex_pc            <= id_pc;
            ex_pc_plus4      <= id_pc_plus4;
            ex_inst          <= id_inst;
            ex_rs1_data      <= id_rs1_data;
            ex_rs2_data      <= id_rs2_data;
            ex_imm           <= id_imm;
            ex_rs1           <= id_rs1;
            ex_rs2           <= id_rs2;
            ex_rd            <= id_rd;
            ex_funct3        <= id_funct3;
            ex_reg_write     <= id_reg_write;
            ex_mem_read      <= id_mem_read;
            ex_mem_write     <= id_mem_write;
            ex_branch        <= id_branch;
            ex_jump          <= id_jump;
            ex_jalr          <= id_jalr;
            ex_alu_src_a_pc  <= id_alu_src_a_pc;
            ex_alu_src_b_imm <= id_alu_src_b_imm;
            ex_wb_sel        <= id_wb_sel;
            ex_alu_op        <= id_alu_op;
            ex_illegal_inst  <= id_illegal_inst;
        end
    end

endmodule
