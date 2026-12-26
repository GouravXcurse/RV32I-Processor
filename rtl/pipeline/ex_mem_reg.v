// ============================================================================
// Module: ex_mem_reg
// Description: EX/MEM pipeline register.
// ============================================================================

`include "rv32i_defs.vh"

module ex_mem_reg (
    input  wire        clk,
    input  wire        rst,
    // Data inputs
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_pc_plus4,
    input  wire [31:0] ex_inst,
    input  wire [31:0] ex_alu_result,
    input  wire [31:0] ex_rs2_data,
    input  wire [31:0] ex_imm,
    input  wire [4:0]  ex_rd,
    input  wire [2:0]  ex_funct3,
    // Control inputs
    input  wire        ex_reg_write,
    input  wire        ex_mem_read,
    input  wire        ex_mem_write,
    input  wire [1:0]  ex_wb_sel,
    // Data outputs
    output reg  [31:0] mem_pc,
    output reg  [31:0] mem_pc_plus4,
    output reg  [31:0] mem_inst,
    output reg  [31:0] mem_alu_result,
    output reg  [31:0] mem_rs2_data,
    output reg  [31:0] mem_imm,
    output reg  [4:0]  mem_rd,
    output reg  [2:0]  mem_funct3,
    // Control outputs
    output reg         mem_reg_write,
    output reg         mem_mem_read,
    output reg         mem_mem_write,
    output reg  [1:0]  mem_wb_sel
);

    always @(posedge clk) begin
        if (rst) begin
            mem_pc         <= 32'h0000_0000;
            mem_pc_plus4   <= 32'h0000_0000;
            mem_inst       <= `RV32I_NOP;
            mem_alu_result <= 32'h0000_0000;
            mem_rs2_data   <= 32'h0000_0000;
            mem_imm        <= 32'h0000_0000;
            mem_rd         <= 5'd0;
            mem_funct3     <= 3'd0;
            mem_reg_write  <= 1'b0;
            mem_mem_read   <= 1'b0;
            mem_mem_write  <= 1'b0;
            mem_wb_sel     <= `WB_ALU;
        end else begin
            mem_pc         <= ex_pc;
            mem_pc_plus4   <= ex_pc_plus4;
            mem_inst       <= ex_inst;
            mem_alu_result <= ex_alu_result;
            mem_rs2_data   <= ex_rs2_data;
            mem_imm        <= ex_imm;
            mem_rd         <= ex_rd;
            mem_funct3     <= ex_funct3;
            mem_reg_write  <= ex_reg_write;
            mem_mem_read   <= ex_mem_read;
            mem_mem_write  <= ex_mem_write;
            mem_wb_sel     <= ex_wb_sel;
        end
    end

endmodule
