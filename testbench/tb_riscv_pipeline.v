// ============================================================================
// Testbench: tb_riscv_pipeline
// Description: Self-checking testbench for 5-stage pipelined riscv_pipeline_top.
//              Counts stall cycles, flush cycles, and forwarded operands.
//              Supports runtime plusargs:
//                +PROG=<name>   +HEX=<path>   +VCD=<path>
//                +TRACE=<path>  +CYCLES=<num>
// License: MIT (Copyright (c) 2025 EE-VLSI)
// ============================================================================

`timescale 1ns/1ps

module tb_riscv_pipeline;

    reg clk;
    reg rst;

    wire [31:0] dbg_if_pc;
    wire [31:0] dbg_wb_pc;
    wire [31:0] dbg_wb_inst;
    wire        dbg_wb_reg_write;
    wire [4:0]  dbg_wb_rd;
    wire [31:0] dbg_wb_data;
    wire        dbg_stall;
    wire        dbg_flush;
    wire [1:0]  dbg_forward_a;
    wire [1:0]  dbg_forward_b;
    wire        dbg_illegal_inst;

    riscv_pipeline_top dut (
        .clk              (clk),
        .rst              (rst),
        .dbg_if_pc        (dbg_if_pc),
        .dbg_wb_pc        (dbg_wb_pc),
        .dbg_wb_inst      (dbg_wb_inst),
        .dbg_wb_reg_write (dbg_wb_reg_write),
        .dbg_wb_rd        (dbg_wb_rd),
        .dbg_wb_data      (dbg_wb_data),
        .dbg_stall        (dbg_stall),
        .dbg_flush        (dbg_flush),
        .dbg_forward_a    (dbg_forward_a),
        .dbg_forward_b    (dbg_forward_b),
        .dbg_illegal_inst (dbg_illegal_inst)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    reg [1023:0] prog_name;
    reg [1023:0] hex_path;
    reg [1023:0] vcd_path;
    reg [1023:0] trace_path;
    integer max_cycles;
    integer cycle;
    integer errors;
    integer stall_cnt;
    integer flush_cnt;
    integer fwd_cnt;
    integer trace_fd;

    function [31:0] read_word;
        input [11:0] byte_addr;
        begin
            read_word = {
                dut.u_dmem.mem[byte_addr + 3],
                dut.u_dmem.mem[byte_addr + 2],
                dut.u_dmem.mem[byte_addr + 1],
                dut.u_dmem.mem[byte_addr + 0]
            };
        end
    endfunction

    task check_word;
        input [11:0] addr;
        input [31:0] expected;
        input [255:0] label;
        reg [31:0] actual;
        begin
            actual = read_word(addr);
            if (actual !== expected) begin
                $display("[FAIL] %0s DMEM[0x%02x]: got 0x%08x (%0d), expected 0x%08x (%0d)",
                         label, addr, actual, $signed(actual), expected, $signed(expected));
                errors = errors + 1;
            end
        end
    endtask

    task check_reg;
        input [4:0]  rnum;
        input [31:0] expected;
        input [255:0] label;
        reg [31:0] actual;
        begin
            actual = (rnum == 5'd0) ? 32'd0 : dut.u_regfile.regs[rnum];
            if (actual !== expected) begin
                $display("[FAIL] %0s x%0d: got 0x%08x (%0d), expected 0x%08x (%0d)",
                         label, rnum, actual, $signed(actual), expected, $signed(expected));
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors     = 0;
        stall_cnt  = 0;
        flush_cnt  = 0;
        fwd_cnt    = 0;
        max_cycles = 600;
        prog_name  = "hazard_test";
        hex_path   = "programs/hazard_test.hex";
        vcd_path   = "";
        trace_path = "";

        if (!$value$plusargs("PROG=%s", prog_name)) prog_name = "hazard_test";
        if (!$value$plusargs("HEX=%s", hex_path))   hex_path  = "programs/hazard_test.hex";
        if (!$value$plusargs("VCD=%s", vcd_path))   vcd_path  = "";
        if (!$value$plusargs("TRACE=%s", trace_path)) trace_path = "";
        if (!$value$plusargs("CYCLES=%d", max_cycles)) max_cycles = 600;

        if (vcd_path != "") begin
            $dumpfile(vcd_path);
            $dumpvars(0, tb_riscv_pipeline);
        end

        trace_fd = 0;
        if (trace_path != "") begin
            trace_fd = $fopen(trace_path, "w");
        end

        $readmemh(hex_path, dut.u_imem.mem);

        rst = 1'b1;
        repeat (3) @(posedge clk);
        rst = 1'b0;

        $display("=== [PIPELINE] Running %0s from %0s (max %0d cycles) ===",
                 prog_name, hex_path, max_cycles);

        for (cycle = 0; cycle < max_cycles; cycle = cycle + 1) begin
            @(negedge clk);
            if (dbg_stall) stall_cnt = stall_cnt + 1;
            if (dbg_flush) flush_cnt = flush_cnt + 1;
            if ((dbg_forward_a != 2'b00) || (dbg_forward_b != 2'b00)) fwd_cnt = fwd_cnt + 1;
            if (dbg_illegal_inst) begin
                $display("[FAIL] Illegal instruction in EX stage at cycle=%0d", cycle);
                errors = errors + 1;
            end
            if (trace_fd != 0) begin
                $fwrite(trace_fd, "[%04d] wb_pc=0x%08x wb_inst=0x%08x we=%0d rd=x%0d wb=0x%08x stall=%0d flush=%0d fa=%0d fb=%0d\n",
                        cycle, dbg_wb_pc, dbg_wb_inst, dbg_wb_reg_write, dbg_wb_rd, dbg_wb_data,
                        dbg_stall, dbg_flush, dbg_forward_a, dbg_forward_b);
            end
            @(posedge clk);
        end

        if (trace_fd != 0) $fclose(trace_fd);

        $display("  Stats: stalls=%0d, flushes=%0d, forwarding_events=%0d",
                 stall_cnt, flush_cnt, fwd_cnt);

        check_reg(5'd0, 32'd0, "x0_invariant");

        if (prog_name == "isa_test") begin
            check_reg(5'd31, 32'd1, "isa_test_pass_flag");
            check_reg(5'd30, 32'd0, "isa_test_err_id");
            check_word(12'h000, 32'd1, "isa_test_sig");
        end else if (prog_name == "hazard_test") begin
            check_reg(5'd31, 32'd1, "hazard_test_pass_flag");
            check_word(12'h000, 32'd1, "hazard_test_sig");
            if (stall_cnt == 0) begin
                $display("[FAIL] hazard_test expected at least 1 load-use stall.");
                errors = errors + 1;
            end
            if (fwd_cnt == 0) begin
                $display("[FAIL] hazard_test expected forwarding events.");
                errors = errors + 1;
            end
            if (flush_cnt == 0) begin
                $display("[FAIL] hazard_test expected branch/jump flush events.");
                errors = errors + 1;
            end
        end else if (prog_name == "fibonacci") begin
            check_word(12'h00, 32'd0,  "fib[0]");
            check_word(12'h04, 32'd1,  "fib[1]");
            check_word(12'h08, 32'd1,  "fib[2]");
            check_word(12'h0c, 32'd2,  "fib[3]");
            check_word(12'h10, 32'd3,  "fib[4]");
            check_word(12'h14, 32'd5,  "fib[5]");
            check_word(12'h18, 32'd8,  "fib[6]");
            check_word(12'h1c, 32'd13, "fib[7]");
            check_word(12'h20, 32'd21, "fib[8]");
            check_word(12'h24, 32'd34, "fib[9]");
            check_word(12'h28, 32'd55, "fib[10]");
            check_word(12'h2c, 32'd89, "fib[11]");
            check_reg(5'd10, 32'd89, "fib_a0");
        end else if (prog_name == "array_sum") begin
            check_word(12'h18, 32'd70, "array_sum_mem");
            check_reg(5'd10, 32'd70, "array_sum_a0");
        end else if (prog_name == "bubble_sort") begin
            check_word(12'h00, -32'd18, "sort[0]");
            check_word(12'h04, -32'd5,  "sort[1]");
            check_word(12'h08,  32'd0,  "sort[2]");
            check_word(12'h0c,  32'd7,  "sort[3]");
            check_word(12'h10,  32'd12, "sort[4]");
            check_word(12'h14,  32'd34, "sort[5]");
            check_reg(5'd10, -32'd18, "sort_min");
            check_reg(5'd11,  32'd34, "sort_max");
        end else if (prog_name == "calculator") begin
            check_word(12'h00,  32'd21,  "calc_add");
            check_word(12'h04,  32'd33,  "calc_sub");
            check_word(12'h08,  32'd26,  "calc_and");
            check_word(12'h0c, -32'd5,   "calc_or");
            check_word(12'h10, -32'd31,  "calc_xor");
            check_word(12'h14,  32'd108, "calc_slli");
            check_word(12'h18,  32'd6,   "calc_srli");
            check_word(12'h1c, -32'd3,   "calc_srai");
            check_word(12'h20,  32'd1,   "calc_slt");
            check_word(12'h24,  32'd0,   "calc_sltu");
        end

        if (errors == 0) begin
            $display("[PASS] PIPELINE %0s completed with 0 errors.", prog_name);
        end else begin
            $display("[FAIL] PIPELINE %0s completed with %0d error(s).", prog_name, errors);
            $fatal(1, "Verification failed");
        end
        $finish;
    end

endmodule
