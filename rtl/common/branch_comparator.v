// ============================================================================
// Module: branch_comparator
// Description: Evaluates all six RV32I conditional branch conditions
//              (BEQ, BNE, BLT, BGE, BLTU, BGEU).
// ============================================================================

`include "rv32i_defs.vh"

module branch_comparator (
    input  wire [31:0] rs1_data,
    input  wire [31:0] rs2_data,
    input  wire [2:0]  funct3,
    output reg         branch_taken
);

    always @(*) begin
        case (funct3)
            `BR_BEQ:  branch_taken = (rs1_data == rs2_data);
            `BR_BNE:  branch_taken = (rs1_data != rs2_data);
            `BR_BLT:  branch_taken = ($signed(rs1_data) <  $signed(rs2_data));
            `BR_BGE:  branch_taken = ($signed(rs1_data) >= $signed(rs2_data));
            `BR_BLTU: branch_taken = (rs1_data <  rs2_data);
            `BR_BGEU: branch_taken = (rs1_data >= rs2_data);
            default:  branch_taken = 1'b0;
        endcase
    end

endmodule
