// ============================================================================
// Module: alu
// Description: 32-bit RV32I Arithmetic Logic Unit supporting ADD, SUB, SLL,
//              SLT, SLTU, XOR, SRL, SRA, OR, AND, and PASS_B.
//              Shift amounts use only operand_b[4:0] per RV32I spec.
// ============================================================================

`include "rv32i_defs.vh"

module alu (
    input  wire [31:0] operand_a,
    input  wire [31:0] operand_b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] result,
    output wire        zero
);

    wire [4:0] shamt = operand_b[4:0];

    always @(*) begin
        case (alu_op)
            `ALU_ADD:   result = operand_a + operand_b;
            `ALU_SUB:   result = operand_a - operand_b;
            `ALU_SLL:   result = operand_a << shamt;
            `ALU_SLT:   result = ($signed(operand_a) < $signed(operand_b)) ? 32'd1 : 32'd0;
            `ALU_SLTU:  result = (operand_a < operand_b) ? 32'd1 : 32'd0;
            `ALU_XOR:   result = operand_a ^ operand_b;
            `ALU_SRL:   result = operand_a >> shamt;
            `ALU_SRA:   result = $signed(operand_a) >>> shamt;
            `ALU_OR:    result = operand_a | operand_b;
            `ALU_AND:   result = operand_a & operand_b;
            `ALU_PASSB: result = operand_b;
            default:    result = 32'h0000_0000;
        endcase
    end

    assign zero = (result == 32'h0000_0000);

endmodule
