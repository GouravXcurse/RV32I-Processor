// ============================================================================
// Module: riscv_single_cycle_top
// Description: Modular, synthesizable single-cycle RV32I processor top module.
//              Connects Program Counter, Instruction Memory, Decoder, Register
//              File, Immediate Generator, Control Unit, Branch Comparator,
//              ALU, Data Memory, and Writeback Multiplexer.
// License: MIT (Copyright (c) 2025 EE-VLSI)
// ============================================================================

`include "rv32i_defs.vh"

module riscv_single_cycle_top #(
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
    // Observable debug / trace ports
    output wire [31:0] dbg_pc,
    output wire [31:0] dbg_inst,
    output wire        dbg_reg_write,
    output wire [4:0]  dbg_rd,
    output wire [31:0] dbg_wb_data,
    output wire        dbg_mem_read,
    output wire        dbg_mem_write,
    output wire [31:0] dbg_mem_addr,
    output wire [31:0] dbg_mem_wdata,
    output wire [31:0] dbg_mem_rdata,
    output wire        dbg_branch_taken,
    output wire        dbg_illegal_inst
);

    // ------------------------------------------------------------------------
    // Internal wires
    // ------------------------------------------------------------------------
    wire [31:0] pc;
    wire [31:0] pc_plus4;
    wire [31:0] next_pc;
    wire [31:0] inst;

    // Decoded fields
    wire [6:0]  opcode;
    wire [4:0]  rd;
    wire [2:0]  funct3;
    wire [4:0]  rs1;
    wire [4:0]  rs2;
    wire [6:0]  funct7;

    // Control signals
    wire        reg_write;
    wire        mem_read;
    wire        mem_write;
    wire        branch;
    wire        jump;
    wire        jalr;
    wire        alu_src_a_pc;
    wire        alu_src_b_imm;
    wire [1:0]  wb_sel;
    wire [2:0]  imm_sel;
    wire [3:0]  alu_op;
    wire        illegal_inst;

    // Datapath signals
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm_out;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] alu_result;
    wire        alu_zero;
    wire        branch_taken;
    wire [31:0] mem_read_data;
    wire [31:0] wb_data;

    // ------------------------------------------------------------------------
    // Instruction Fetch (IF)
    // ------------------------------------------------------------------------
    assign pc_plus4 = pc + 32'd4;

    wire [31:0] branch_target = pc + imm_out;
    wire [31:0] jalr_target   = (rs1_data + imm_out) & 32'hFFFF_FFFE;
    wire        take_branch   = branch && branch_taken;

    assign next_pc = jalr        ? jalr_target   :
                     (jump || take_branch) ? branch_target :
                     pc_plus4;

    program_counter #(
        .RESET_ADDR(RESET_ADDR)
    ) u_pc (
        .clk     (clk),
        .rst     (rst),
        .en      (1'b1),
        .next_pc (next_pc),
        .pc      (pc)
    );

    instruction_memory #(
        .DEPTH_WORDS (IMEM_DEPTH_WORDS),
        .ADDR_WIDTH  (IMEM_ADDR_WIDTH),
        .INIT_FILE   (IMEM_INIT_FILE)
    ) u_imem (
        .addr (pc),
        .inst (inst)
    );

    // ------------------------------------------------------------------------
    // Instruction Decode (ID)
    // ------------------------------------------------------------------------
    instruction_decoder u_decoder (
        .inst   (inst),
        .opcode (opcode),
        .rd     (rd),
        .funct3 (funct3),
        .rs1    (rs1),
        .rs2    (rs2),
        .funct7 (funct7)
    );

    control_unit u_ctrl (
        .opcode        (opcode),
        .funct3        (funct3),
        .funct7        (funct7),
        .reg_write     (reg_write),
        .mem_read      (mem_read),
        .mem_write     (mem_write),
        .branch        (branch),
        .jump          (jump),
        .jalr          (jalr),
        .alu_src_a_pc  (alu_src_a_pc),
        .alu_src_b_imm (alu_src_b_imm),
        .wb_sel        (wb_sel),
        .imm_sel       (imm_sel),
        .alu_op        (alu_op),
        .illegal_inst  (illegal_inst)
    );

    register_file #(
        .INTERNAL_BYPASS(0)
    ) u_regfile (
        .clk      (clk),
        .rst      (rst),
        .we       (reg_write),
        .rs1_addr (rs1),
        .rs2_addr (rs2),
        .rd_addr  (rd),
        .rd_data  (wb_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    immediate_generator u_immgen (
        .inst    (inst),
        .imm_sel (imm_sel),
        .imm_out (imm_out)
    );

    // ------------------------------------------------------------------------
    // Execute (EX)
    // ------------------------------------------------------------------------
    branch_comparator u_br_cmp (
        .rs1_data     (rs1_data),
        .rs2_data     (rs2_data),
        .funct3       (funct3),
        .branch_taken (branch_taken)
    );

    assign alu_a = alu_src_a_pc  ? pc      : rs1_data;
    assign alu_b = alu_src_b_imm ? imm_out : rs2_data;

    alu u_alu (
        .operand_a (alu_a),
        .operand_b (alu_b),
        .alu_op    (alu_op),
        .result    (alu_result),
        .zero      (alu_zero)
    );

    // ------------------------------------------------------------------------
    // Memory Access (MEM)
    // ------------------------------------------------------------------------
    data_memory #(
        .DEPTH_BYTES (DMEM_DEPTH_BYTES),
        .ADDR_WIDTH  (DMEM_ADDR_WIDTH),
        .INIT_FILE   (DMEM_INIT_FILE)
    ) u_dmem (
        .clk        (clk),
        .mem_read   (mem_read),
        .mem_write  (mem_write),
        .funct3     (funct3),
        .addr       (alu_result),
        .write_data (rs2_data),
        .read_data  (mem_read_data)
    );

    // ------------------------------------------------------------------------
    // Writeback (WB)
    // ------------------------------------------------------------------------
    writeback_mux u_wbmux (
        .wb_sel     (wb_sel),
        .alu_result (alu_result),
        .mem_data   (mem_read_data),
        .pc_plus4   (pc_plus4),
        .imm_data   (imm_out),
        .wb_data    (wb_data)
    );

    // ------------------------------------------------------------------------
    // Debug / Trace Assignments
    // ------------------------------------------------------------------------
    assign dbg_pc           = pc;
    assign dbg_inst         = inst;
    assign dbg_reg_write    = reg_write;
    assign dbg_rd           = rd;
    assign dbg_wb_data      = wb_data;
    assign dbg_mem_read     = mem_read;
    assign dbg_mem_write    = mem_write;
    assign dbg_mem_addr     = alu_result;
    assign dbg_mem_wdata    = rs2_data;
    assign dbg_mem_rdata    = mem_read_data;
    assign dbg_branch_taken = take_branch || jump;
    assign dbg_illegal_inst = illegal_inst;

endmodule
