// ============================================================================
// Module: forwarding_unit
// Description: Resolves EX-stage data hazards by forwarding results from
//              EX/MEM (priority) or MEM/WB to the rs1 and rs2 operands.
//              forward_* encoding:
//                2'b00 -> No forwarding (use ID/EX register value)
//                2'b10 -> Forward from EX/MEM stage
//                2'b01 -> Forward from MEM/WB stage
// ============================================================================

module forwarding_unit (
    input  wire [4:0] id_ex_rs1,
    input  wire [4:0] id_ex_rs2,
    input  wire [4:0] ex_mem_rd,
    input  wire       ex_mem_reg_write,
    input  wire       ex_mem_mem_read,
    input  wire [4:0] mem_wb_rd,
    input  wire       mem_wb_reg_write,
    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b
);

    always @(*) begin
        // Default: no forwarding
        forward_a = 2'b00;
        forward_b = 2'b00;

        // Forward A (rs1): EX/MEM takes priority over MEM/WB; never forward x0 or unready load
        if (ex_mem_reg_write && !ex_mem_mem_read && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1)) begin
            forward_a = 2'b10;
        end else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1)) begin
            forward_a = 2'b01;
        end

        // Forward B (rs2): EX/MEM takes priority over MEM/WB; never forward x0 or unready load
        if (ex_mem_reg_write && !ex_mem_mem_read && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2)) begin
            forward_b = 2'b10;
        end else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2)) begin
            forward_b = 2'b01;
        end
    end

endmodule
