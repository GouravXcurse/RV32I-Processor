// ============================================================================
// Module: mem_wb_reg
// Description: MEM/WB pipeline register.
// ============================================================================

`include "rv32i_defs.vh"

module mem_wb_reg (
    input  wire        clk,
    input  wire        rst,
    // Data inputs
    input  wire [31:0] mem_pc,
    input  wire [31:0] mem_pc_plus4,
    input  wire [31:0] mem_inst,
    input  wire [31:0] mem_alu_result,
    input  wire [31:0] mem_read_data,
    input  wire [31:0] mem_imm,
    input  wire [4:0]  mem_rd,
    // Control inputs
    input  wire        mem_reg_write,
    input  wire [1:0]  mem_wb_sel,
    // Data outputs
    output reg  [31:0] wb_pc,
    output reg  [31:0] wb_pc_plus4,
    output reg  [31:0] wb_inst,
    output reg  [31:0] wb_alu_result,
    output reg  [31:0] wb_read_data,
    output reg  [31:0] wb_imm,
    output reg  [4:0]  wb_rd,
    // Control outputs
    output reg         wb_reg_write,
    output reg  [1:0]  wb_wb_sel
);

    always @(posedge clk) begin
        if (rst) begin
            wb_pc         <= 32'h0000_0000;
            wb_pc_plus4   <= 32'h0000_0000;
            wb_inst       <= `RV32I_NOP;
            wb_alu_result <= 32'h0000_0000;
            wb_read_data  <= 32'h0000_0000;
            wb_imm        <= 32'h0000_0000;
            wb_rd         <= 5'd0;
            wb_reg_write  <= 1'b0;
            wb_wb_sel     <= `WB_ALU;
        end else begin
            wb_pc         <= mem_pc;
            wb_pc_plus4   <= mem_pc_plus4;
            wb_inst       <= mem_inst;
            wb_alu_result <= mem_alu_result;
            wb_read_data  <= mem_read_data;
            wb_imm        <= mem_imm;
            wb_rd         <= mem_rd;
            wb_reg_write  <= mem_reg_write;
            wb_wb_sel     <= mem_wb_sel;
        end
    end

endmodule
