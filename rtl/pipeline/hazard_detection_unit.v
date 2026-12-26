// ============================================================================
// Module: hazard_detection_unit
// Description: Detects load-use data hazards (1-cycle stall) and EX-stage
//              control hazards (branch taken / JAL / JALR -> 2-cycle flush
//              of IF/ID and ID/EX).
// ============================================================================

module hazard_detection_unit (
    input  wire [4:0] if_id_rs1,
    input  wire [4:0] if_id_rs2,
    input  wire [4:0] id_ex_rd,
    input  wire       id_ex_mem_read,
    input  wire       ex_pc_redirect,
    output reg        pc_en,
    output reg        if_id_en,
    output reg        if_id_flush,
    output reg        id_ex_flush,
    output reg        stall_load_use
);

    wire load_use_hazard = id_ex_mem_read && (id_ex_rd != 5'd0) &&
                           ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));

    always @(*) begin
        // Default: normal pipeline advance
        pc_en          = 1'b1;
        if_id_en       = 1'b1;
        if_id_flush    = 1'b0;
        id_ex_flush    = 1'b0;
        stall_load_use = 1'b0;

        if (ex_pc_redirect) begin
            // Control hazard takes priority: redirect PC and flush wrong-path instructions
            pc_en       = 1'b1;
            if_id_en    = 1'b1;
            if_id_flush = 1'b1;
            id_ex_flush = 1'b1;
        end else if (load_use_hazard) begin
            // Load-use stall: freeze PC and IF/ID, inject bubble into ID/EX
            pc_en          = 1'b0;
            if_id_en       = 1'b0;
            id_ex_flush    = 1'b1;
            stall_load_use = 1'b1;
        end
    end

endmodule
