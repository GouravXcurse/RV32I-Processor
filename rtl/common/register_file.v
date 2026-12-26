// ============================================================================
// Module: register_file
// Description: 32 x 32-bit general-purpose RV32I register file.
//              - Register x0 is hardwired to zero (reads 0, writes ignored).
//              - Synchronous write on rising clock edge.
//              - Combinational read with optional write-through bypass
//                (INTERNAL_BYPASS=1) for 5-stage pipeline WB->ID hazard fix.
// ============================================================================

module register_file #(
    parameter INTERNAL_BYPASS = 0
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_data,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);

    reg [31:0] regs [0:31];
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'h0000_0000;
            end
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_data;
        end
    end

    generate
        if (INTERNAL_BYPASS) begin : gen_bypass
            assign rs1_data = (rs1_addr == 5'd0) ? 32'h0000_0000 :
                              (we && (rd_addr == rs1_addr)) ? rd_data : regs[rs1_addr];
            assign rs2_data = (rs2_addr == 5'd0) ? 32'h0000_0000 :
                              (we && (rd_addr == rs2_addr)) ? rd_data : regs[rs2_addr];
        end else begin : gen_no_bypass
            assign rs1_data = (rs1_addr == 5'd0) ? 32'h0000_0000 : regs[rs1_addr];
            assign rs2_data = (rs2_addr == 5'd0) ? 32'h0000_0000 : regs[rs2_addr];
        end
    endgenerate

endmodule
