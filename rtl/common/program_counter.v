// ============================================================================
// Module: program_counter
// Description: Synchronous 32-bit Program Counter with active-high reset and
//              enable (used for pipeline stalling).
// ============================================================================

module program_counter #(
    parameter RESET_ADDR = 32'h0000_0000
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,
    input  wire [31:0] next_pc,
    output reg  [31:0] pc
);

    always @(posedge clk) begin
        if (rst) begin
            pc <= RESET_ADDR;
        end else if (en) begin
            pc <= next_pc;
        end
    end

endmodule
