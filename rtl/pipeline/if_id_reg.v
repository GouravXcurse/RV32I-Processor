// ============================================================================
// Module: if_id_reg
// Description: IF/ID pipeline register with synchronous reset, enable (stall),
//              and synchronous flush (inserts RV32I NOP bubble).
// ============================================================================

`include "rv32i_defs.vh"

module if_id_reg (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,
    input  wire        flush,
    input  wire [31:0] if_pc,
    input  wire [31:0] if_pc_plus4,
    input  wire [31:0] if_inst,
    output reg  [31:0] id_pc,
    output reg  [31:0] id_pc_plus4,
    output reg  [31:0] id_inst
);

    always @(posedge clk) begin
        if (rst || flush) begin
            id_pc       <= 32'h0000_0000;
            id_pc_plus4 <= 32'h0000_0000;
            id_inst     <= `RV32I_NOP;
        end else if (en) begin
            id_pc       <= if_pc;
            id_pc_plus4 <= if_pc_plus4;
            id_inst     <= if_inst;
        end
    end

endmodule
