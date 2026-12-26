// ============================================================================
// Module: riscv_pipeline_top
// Description: Modular, synthesizable 5-stage pipelined RV32I processor
//              (IF -> ID -> EX -> MEM -> WB).
//              Features:
//              - EX/MEM and MEM/WB data forwarding to EX stage
//                (correctly handles LUI, JAL, and JALR results)
//              - Register file internal write-through bypass (WB -> ID)
//              - Load-use hazard detection with 1-cycle stall & bubble
//              - Branch / JAL / JALR resolution in EX with 2-cycle flush
//              - Full RV32I base integer instruction support
// License: MIT (Copyright (c) 2025 EE-VLSI)
// ============================================================================

`include "rv32i_defs.vh"

module riscv_pipeline_top #(
    parameter IMEM_DEPTH_WORDS = 1024,
    parameter IMEM_ADDR_WIDTH  = 10,
    parameter IMEM_INIT_FILE   = "",
    parameter DMEM_DEPTH_BYTES = 4096,
    parameter DMEM_ADDR_WIDTH  = 12,
    parameter DMEM_INIT_FILE   = "",
    parameter RESET_ADDR       = 32'h0000_0000
) (
    input  wire        clk,
    input  wire        rst,
    // Observable debug / trace ports (WB stage retired instruction)
    output wire [31:0] dbg_if_pc,
    output wire [31:0] dbg_wb_pc,
    output wire [31:0] dbg_wb_inst,
    output wire        dbg_wb_reg_write,
    output wire [4:0]  dbg_wb_rd,
    output wire [31:0] dbg_wb_data,
    output wire        dbg_stall,
    output wire        dbg_flush,
    output wire [1:0]  dbg_forward_a,
    output wire [1:0]  dbg_forward_b,
    output wire        dbg_illegal_inst
);

    // ========================================================================
    // IF Stage Signals
    // ========================================================================
    wire [31:0] if_pc;
    wire [31:0] if_pc_plus4 = if_pc + 32'd4;
    wire [31:0] if_inst;
    wire [31:0] next_pc;

    wire        pc_en;
    wire        if_id_en;
    wire        if_id_flush;
    wire        id_ex_flush;
    wire        stall_load_use;

    // Redirect signals from EX stage
    wire        ex_pc_redirect;
    wire [31:0] ex_target_pc;

    assign next_pc = ex_pc_redirect ? ex_target_pc : if_pc_plus4;

    program_counter #(
        .RESET_ADDR(RESET_ADDR)
    ) u_pc (
        .clk     (clk),
        .rst     (rst),
        .en      (pc_en),
        .next_pc (next_pc),
        .pc      (if_pc)
    );

    instruction_memory #(
        .DEPTH_WORDS (IMEM_DEPTH_WORDS),
        .ADDR_WIDTH  (IMEM_ADDR_WIDTH),
        .INIT_FILE   (IMEM_INIT_FILE)
    ) u_imem (
        .addr (if_pc),
        .inst (if_inst)
    );

    // ========================================================================
    // IF/ID Pipeline Register
    // ========================================================================
    wire [31:0] id_pc;
    wire [31:0] id_pc_plus4;
    wire [31:0] id_inst;

    if_id_reg u_if_id (
        .clk         (clk),
        .rst         (rst),
        .en          (if_id_en),
        .flush       (if_id_flush),
        .if_pc       (if_pc),
        .if_pc_plus4 (if_pc_plus4),
        .if_inst     (if_inst),
        .id_pc       (id_pc),
        .id_pc_plus4 (id_pc_plus4),
        .id_inst     (id_inst)
    );

    // ========================================================================
    // ID Stage Signals
    // ========================================================================
    wire [6:0]  id_opcode;
    wire [4:0]  id_rd;
    wire [2:0]  id_funct3;
    wire [4:0]  id_rs1;
    wire [4:0]  id_rs2;
    wire [6:0]  id_funct7;

    wire        id_reg_write;
    wire        id_mem_read;
    wire        id_mem_write;
    wire        id_branch;
    wire        id_jump;
    wire        id_jalr;
    wire        id_alu_src_a_pc;
    wire        id_alu_src_b_imm;
    wire [1:0]  id_wb_sel;
    wire [2:0]  id_imm_sel;
    wire [3:0]  id_alu_op;
    wire        id_illegal_inst;

    wire [31:0] id_rs1_data;
    wire [31:0] id_rs2_data;
    wire [31:0] id_imm;

    // WB feedback wires
    wire        wb_reg_write;
    wire [4:0]  wb_rd;
    wire [31:0] wb_data;

    instruction_decoder u_decoder (
        .inst   (id_inst),
        .opcode (id_opcode),
        .rd     (id_rd),
        .funct3 (id_funct3),
        .rs1    (id_rs1),
        .rs2    (id_rs2),
        .funct7 (id_funct7)
    );

    control_unit u_ctrl (
        .opcode        (id_opcode),
        .funct3        (id_funct3),
        .funct7        (id_funct7),
        .reg_write     (id_reg_write),
        .mem_read      (id_mem_read),
        .mem_write     (id_mem_write),
        .branch        (id_branch),
        .jump          (id_jump),
        .jalr          (id_jalr),
        .alu_src_a_pc  (id_alu_src_a_pc),
        .alu_src_b_imm (id_alu_src_b_imm),
        .wb_sel        (id_wb_sel),
        .imm_sel       (id_imm_sel),
        .alu_op        (id_alu_op),
        .illegal_inst  (id_illegal_inst)
    );

    register_file #(
        .INTERNAL_BYPASS(1)
    ) u_regfile (
        .clk      (clk),
        .rst      (rst),
        .we       (wb_reg_write),
        .rs1_addr (id_rs1),
        .rs2_addr (id_rs2),
        .rd_addr  (wb_rd),
        .rd_data  (wb_data),
        .rs1_data (id_rs1_data),
        .rs2_data (id_rs2_data)
    );

    immediate_generator u_immgen (
        .inst    (id_inst),
        .imm_sel (id_imm_sel),
        .imm_out (id_imm)
    );

    // ========================================================================
    // ID/EX Pipeline Register
    // ========================================================================
    wire [31:0] ex_pc;
    wire [31:0] ex_pc_plus4;
    wire [31:0] ex_inst;
    wire [31:0] ex_rs1_data;
    wire [31:0] ex_rs2_data;
    wire [31:0] ex_imm;
    wire [4:0]  ex_rs1;
    wire [4:0]  ex_rs2;
    wire [4:0]  ex_rd;
    wire [2:0]  ex_funct3;

    wire        ex_reg_write;
    wire        ex_mem_read;
    wire        ex_mem_write;
    wire        ex_branch;
    wire        ex_jump;
    wire        ex_jalr;
    wire        ex_alu_src_a_pc;
    wire        ex_alu_src_b_imm;
    wire [1:0]  ex_wb_sel;
    wire [3:0]  ex_alu_op;
    wire        ex_illegal_inst;

    id_ex_reg u_id_ex (
        .clk              (clk),
        .rst              (rst),
        .flush            (id_ex_flush),
        .id_pc            (id_pc),
        .id_pc_plus4      (id_pc_plus4),
        .id_inst          (id_inst),
        .id_rs1_data      (id_rs1_data),
        .id_rs2_data      (id_rs2_data),
        .id_imm           (id_imm),
        .id_rs1           (id_rs1),
        .id_rs2           (id_rs2),
        .id_rd            (id_rd),
        .id_funct3        (id_funct3),
        .id_reg_write     (id_reg_write),
        .id_mem_read      (id_mem_read),
        .id_mem_write     (id_mem_write),
        .id_branch        (id_branch),
        .id_jump          (id_jump),
        .id_jalr          (id_jalr),
        .id_alu_src_a_pc  (id_alu_src_a_pc),
        .id_alu_src_b_imm (id_alu_src_b_imm),
        .id_wb_sel        (id_wb_sel),
        .id_alu_op        (id_alu_op),
        .id_illegal_inst  (id_illegal_inst),
        .ex_pc            (ex_pc),
        .ex_pc_plus4      (ex_pc_plus4),
        .ex_inst          (ex_inst),
        .ex_rs1_data      (ex_rs1_data),
        .ex_rs2_data      (ex_rs2_data),
        .ex_imm           (ex_imm),
        .ex_rs1           (ex_rs1),
        .ex_rs2           (ex_rs2),
        .ex_rd            (ex_rd),
        .ex_funct3        (ex_funct3),
        .ex_reg_write     (ex_reg_write),
        .ex_mem_read      (ex_mem_read),
        .ex_mem_write     (ex_mem_write),
        .ex_branch        (ex_branch),
        .ex_jump          (ex_jump),
        .ex_jalr          (ex_jalr),
        .ex_alu_src_a_pc  (ex_alu_src_a_pc),
        .ex_alu_src_b_imm (ex_alu_src_b_imm),
        .ex_wb_sel        (ex_wb_sel),
        .ex_alu_op        (ex_alu_op),
        .ex_illegal_inst  (ex_illegal_inst)
    );

    // ========================================================================
    // EX Stage (with Forwarding, Branch Resolution, ALU)
    // ========================================================================
    wire [31:0] mem_pc;
    wire [31:0] mem_pc_plus4;
    wire [31:0] mem_inst;
    wire [31:0] mem_alu_result;
    wire [31:0] mem_rs2_data;
    wire [31:0] mem_imm;
    wire [4:0]  mem_rd;
    wire [2:0]  mem_funct3;
    wire        mem_reg_write;
    wire        mem_mem_read;
    wire        mem_mem_write;
    wire [1:0]  mem_wb_sel;

    // Correct forwarded value from EX/MEM stage (handles ALU, PC+4, and LUI imm)
    wire [31:0] ex_mem_fwd_data = (mem_wb_sel == `WB_PC4) ? mem_pc_plus4 :
                                  (mem_wb_sel == `WB_IMM) ? mem_imm      :
                                  mem_alu_result;

    wire [1:0] forward_a;
    wire [1:0] forward_b;

    forwarding_unit u_fwd (
        .id_ex_rs1        (ex_rs1),
        .id_ex_rs2        (ex_rs2),
        .ex_mem_rd        (mem_rd),
        .ex_mem_reg_write (mem_reg_write),
        .ex_mem_mem_read  (mem_mem_read),
        .mem_wb_rd        (wb_rd),
        .mem_wb_reg_write (wb_reg_write),
        .forward_a        (forward_a),
        .forward_b        (forward_b)
    );

    wire [31:0] fwd_rs1_data = (forward_a == 2'b10) ? ex_mem_fwd_data :
                               (forward_a == 2'b01) ? wb_data         :
                               ex_rs1_data;

    wire [31:0] fwd_rs2_data = (forward_b == 2'b10) ? ex_mem_fwd_data :
                               (forward_b == 2'b01) ? wb_data         :
                               ex_rs2_data;

    wire ex_branch_taken;

    branch_comparator u_br_cmp (
        .rs1_data     (fwd_rs1_data),
        .rs2_data     (fwd_rs2_data),
        .funct3       (ex_funct3),
        .branch_taken (ex_branch_taken)
    );

    wire [31:0] ex_branch_target = ex_pc + ex_imm;
    wire [31:0] ex_jalr_target   = (fwd_rs1_data + ex_imm) & 32'hFFFF_FFFE;

    assign ex_pc_redirect = ex_jump || (ex_branch && ex_branch_taken);
    assign ex_target_pc   = ex_jalr ? ex_jalr_target : ex_branch_target;

    wire [31:0] ex_alu_a = ex_alu_src_a_pc  ? ex_pc  : fwd_rs1_data;
    wire [31:0] ex_alu_b = ex_alu_src_b_imm ? ex_imm : fwd_rs2_data;
    wire [31:0] ex_alu_result;
    wire        ex_alu_zero;

    alu u_alu (
        .operand_a (ex_alu_a),
        .operand_b (ex_alu_b),
        .alu_op    (ex_alu_op),
        .result    (ex_alu_result),
        .zero      (ex_alu_zero)
    );

    // Hazard Detection Unit
    hazard_detection_unit u_hazard (
        .if_id_rs1      (id_rs1),
        .if_id_rs2      (id_rs2),
        .id_ex_rd       (ex_rd),
        .id_ex_mem_read (ex_mem_read),
        .ex_pc_redirect (ex_pc_redirect),
        .pc_en          (pc_en),
        .if_id_en       (if_id_en),
        .if_id_flush    (if_id_flush),
        .id_ex_flush    (id_ex_flush),
        .stall_load_use (stall_load_use)
    );

    // ========================================================================
    // EX/MEM Pipeline Register
    // ========================================================================
    ex_mem_reg u_ex_mem (
        .clk            (clk),
        .rst            (rst),
        .ex_pc          (ex_pc),
        .ex_pc_plus4    (ex_pc_plus4),
        .ex_inst        (ex_inst),
        .ex_alu_result  (ex_alu_result),
        .ex_rs2_data    (fwd_rs2_data),
        .ex_imm         (ex_imm),
        .ex_rd          (ex_rd),
        .ex_funct3      (ex_funct3),
        .ex_reg_write   (ex_reg_write),
        .ex_mem_read    (ex_mem_read),
        .ex_mem_write   (ex_mem_write),
        .ex_wb_sel      (ex_wb_sel),
        .mem_pc         (mem_pc),
        .mem_pc_plus4   (mem_pc_plus4),
        .mem_inst       (mem_inst),
        .mem_alu_result (mem_alu_result),
        .mem_rs2_data   (mem_rs2_data),
        .mem_imm        (mem_imm),
        .mem_rd         (mem_rd),
        .mem_funct3     (mem_funct3),
        .mem_reg_write  (mem_reg_write),
        .mem_mem_read   (mem_mem_read),
        .mem_mem_write  (mem_mem_write),
        .mem_wb_sel     (mem_wb_sel)
    );

    // ========================================================================
    // MEM Stage
    // ========================================================================
    wire [31:0] mem_read_data;

    data_memory #(
        .DEPTH_BYTES (DMEM_DEPTH_BYTES),
        .ADDR_WIDTH  (DMEM_ADDR_WIDTH),
        .INIT_FILE   (DMEM_INIT_FILE)
    ) u_dmem (
        .clk        (clk),
        .mem_read   (mem_mem_read),
        .mem_write  (mem_mem_write),
        .funct3     (mem_funct3),
        .addr       (mem_alu_result),
        .write_data (mem_rs2_data),
        .read_data  (mem_read_data)
    );

    // ========================================================================
    // MEM/WB Pipeline Register
    // ========================================================================
    wire [31:0] wb_pc;
    wire [31:0] wb_pc_plus4;
    wire [31:0] wb_inst;
    wire [31:0] wb_alu_result;
    wire [31:0] wb_read_data;
    wire [31:0] wb_imm;
    wire [1:0]  wb_wb_sel;

    mem_wb_reg u_mem_wb (
        .clk            (clk),
        .rst            (rst),
        .mem_pc         (mem_pc),
        .mem_pc_plus4   (mem_pc_plus4),
        .mem_inst       (mem_inst),
        .mem_alu_result (mem_alu_result),
        .mem_read_data  (mem_read_data),
        .mem_imm        (mem_imm),
        .mem_rd         (mem_rd),
        .mem_reg_write  (mem_reg_write),
        .mem_wb_sel     (mem_wb_sel),
        .wb_pc          (wb_pc),
        .wb_pc_plus4    (wb_pc_plus4),
        .wb_inst        (wb_inst),
        .wb_alu_result  (wb_alu_result),
        .wb_read_data   (wb_read_data),
        .wb_imm         (wb_imm),
        .wb_rd          (wb_rd),
        .wb_reg_write   (wb_reg_write),
        .wb_wb_sel      (wb_wb_sel)
    );

    // ========================================================================
    // WB Stage
    // ========================================================================
    writeback_mux u_wbmux (
        .wb_sel     (wb_wb_sel),
        .alu_result (wb_alu_result),
        .mem_data   (wb_read_data),
        .pc_plus4   (wb_pc_plus4),
        .imm_data   (wb_imm),
        .wb_data    (wb_data)
    );

    // ========================================================================
    // Debug / Trace Assignments
    // ========================================================================
    assign dbg_if_pc        = if_pc;
    assign dbg_wb_pc        = wb_pc;
    assign dbg_wb_inst      = wb_inst;
    assign dbg_wb_reg_write = wb_reg_write;
    assign dbg_wb_rd        = wb_rd;
    assign dbg_wb_data      = wb_data;
    assign dbg_stall        = stall_load_use;
    assign dbg_flush        = ex_pc_redirect;
    assign dbg_forward_a    = forward_a;
    assign dbg_forward_b    = forward_b;
    assign dbg_illegal_inst = ex_illegal_inst;

endmodule
