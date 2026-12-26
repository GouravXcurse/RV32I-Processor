// ============================================================================
// Testbench: tb_riscv_single_cycle
// Description: Self-checking testbench for riscv_single_cycle_top.
//              Supports runtime plusargs:
//                +PROG=<name>   (isa_test | hazard_test | fibonacci |
//                                array_sum | bubble_sort | calculator)
//                +HEX=<path>    (hex file to load into instruction memory)
//                +VCD=<path>    (output VCD waveform file path)
//                +TRACE=<path>  (output retired instruction trace file)
//                +CYCLES=<num>  (maximum clock cycles to simulate)
// License: MIT (Copyright (c) 2025 EE-VLSI)
// ============================================================================

`timescale 1ns/1ps

module tb_riscv_single_cycle;

    reg clk;
    reg rst;

    wire [31:0] dbg_pc;
    wire [31:0] dbg_inst;
    wire        dbg_reg_write;
    wire [4:0]  dbg_rd;
    wire [31:0] dbg_wb_data;
    wire        dbg_mem_read;
    wire        dbg_mem_write;
    wire [31:0] dbg_mem_addr;
    wire [31:0] dbg_mem_wdata;
    wire [31:0] dbg_mem_rdata;
    wire        dbg_branch_taken;
    wire        dbg_illegal_inst;

    riscv_single_cycle_top dut (
        .clk              (clk),
        .rst              (rst),
        .dbg_pc           (dbg_pc),
        .dbg_inst         (dbg_inst),
        .dbg_reg_write    (dbg_reg_write),
        .dbg_rd           (dbg_rd),
        .dbg_wb_data      (dbg_wb_data),
        .dbg_mem_read     (dbg_mem_read),
        .dbg_mem_write    (dbg_mem_write),
        .dbg_mem_addr     (dbg_mem_addr),
        .dbg_mem_wdata    (dbg_mem_wdata),
        .dbg_mem_rdata    (dbg_mem_rdata),
        .dbg_branch_taken (dbg_branch_taken),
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
        max_cycles = 400;
        prog_name  = "isa_test";
        hex_path   = "programs/isa_test.hex";
        vcd_path   = "";
        trace_path = "";

        if (!$value$plusargs("PROG=%s", prog_name)) prog_name = "isa_test";
        if (!$value$plusargs("HEX=%s", hex_path))   hex_path  = "programs/isa_test.hex";
        if (!$value$plusargs("VCD=%s", vcd_path))   vcd_path  = "";
        if (!$value$plusargs("TRACE=%s", trace_path)) trace_path = "";
        if (!$value$plusargs("CYCLES=%d", max_cycles)) max_cycles = 400;

        if (vcd_path != "") begin
            $dumpfile(vcd_path);
            $dumpvars(0, tb_riscv_single_cycle);
        end

        trace_fd = 0;
        if (trace_path != "") begin
            trace_fd = $fopen(trace_path, "w");
        end

        // Load program into instruction memory
        $readmemh(hex_path, dut.u_imem.mem);

        // Apply synchronous reset
        rst = 1'b1;
        repeat (3) @(posedge clk);
        rst = 1'b0;

        $display("=== [SINGLE-CYCLE] Running %0s from %0s (max %0d cycles) ===",
                 prog_name, hex_path, max_cycles);

        for (cycle = 0; cycle < max_cycles; cycle = cycle + 1) begin
            @(negedge clk);
            if (dbg_illegal_inst) begin
                $display("[FAIL] Illegal instruction at PC=0x%08x inst=0x%08x cycle=%0d",
                         dbg_pc, dbg_inst, cycle);
                errors = errors + 1;
            end
            if (trace_fd != 0) begin
                $fwrite(trace_fd, "[%04d] pc=0x%08x inst=0x%08x we=%0d rd=x%0d wb=0x%08x mem_w=%0d\n",
                        cycle, dbg_pc, dbg_inst, dbg_reg_write, dbg_rd, dbg_wb_data, dbg_mem_write);
            end
            @(posedge clk);
        end

        if (trace_fd != 0) $fclose(trace_fd);

        // Always verify x0 == 0
        check_reg(5'd0, 32'd0, "x0_invariant");

        // Program-specific self-checks (matched against golden RV32I ISA simulator)
        if (prog_name == "isa_test") begin
            check_reg(5'd31, 32'd1, "isa_test_pass_flag");
            check_reg(5'd30, 32'd0, "isa_test_err_id");
            check_word(12'h000, 32'd1, "isa_test_sig");
        end else if (prog_name == "hazard_test") begin
            check_reg(5'd31, 32'd1, "hazard_test_pass_flag");
            check_word(12'h000, 32'd1, "hazard_test_sig");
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
            $display("[PASS] SINGLE-CYCLE %0s completed with 0 errors.", prog_name);
        end else begin
            $display("[FAIL] SINGLE-CYCLE %0s completed with %0d error(s).", prog_name, errors);
            $fatal(1, "Verification failed");
        end
        $finish;
    end

endmodule
