// ============================================================================
// Module: writeback_mux
// Description: 4-to-1 writeback data multiplexer selecting between ALU result,
//              Data Memory read data, PC+4 (for JAL/JALR), and U-type immediate
//              (for LUI).
// ============================================================================

`include "rv32i_defs.vh"

module writeback_mux (
    input  wire [1:0]  wb_sel,
    input  wire [31:0] alu_result,
    input  wire [31:0] mem_data,
    input  wire [31:0] pc_plus4,
    input  wire [31:0] imm_data,
    output reg  [31:0] wb_data
);

    always @(*) begin
        case (wb_sel)
            `WB_ALU: wb_data = alu_result;
            `WB_MEM: wb_data = mem_data;
            `WB_PC4: wb_data = pc_plus4;
            `WB_IMM: wb_data = imm_data;
            default: wb_data = 32'h0000_0000;
        endcase
    end

endmodule
