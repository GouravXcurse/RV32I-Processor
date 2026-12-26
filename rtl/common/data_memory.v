// ============================================================================
// Module: data_memory
// Description: Little-endian byte-addressable RV32I Data Memory supporting
//              LB, LH, LW, LBU, LHU, SB, SH, and SW.
//              Synchronous writes on posedge clk, combinational reads.
//              Optional hex initialization file for preloaded data arrays.
// ============================================================================

`include "rv32i_defs.vh"

module data_memory #(
    parameter DEPTH_BYTES = 4096,
    parameter ADDR_WIDTH  = 12,
    parameter INIT_FILE   = ""
) (
    input  wire        clk,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [2:0]  funct3,
    input  wire [31:0] addr,
    input  wire [31:0] write_data,
    output reg  [31:0] read_data
);

    reg [7:0] mem [0:DEPTH_BYTES-1];
`ifndef SYNTHESIS
    integer i;
    initial begin
        for (i = 0; i < DEPTH_BYTES; i = i + 1) begin
            mem[i] = 8'h00;
        end
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end
`endif

    wire [ADDR_WIDTH-1:0] base_addr = addr[ADDR_WIDTH-1:0];
    wire [ADDR_WIDTH-1:0] addr_p1   = base_addr + {{(ADDR_WIDTH-2){1'b0}}, 2'd1};
    wire [ADDR_WIDTH-1:0] addr_p2   = base_addr + {{(ADDR_WIDTH-2){1'b0}}, 2'd2};
    wire [ADDR_WIDTH-1:0] addr_p3   = base_addr + {{(ADDR_WIDTH-2){1'b0}}, 2'd3};

    // Synchronous little-endian byte/halfword/word write
    always @(posedge clk) begin
        if (mem_write) begin
            case (funct3)
                `LS_BYTE: begin
                    mem[base_addr] <= write_data[7:0];
                end
                `LS_HALF: begin
                    mem[base_addr] <= write_data[7:0];
                    mem[addr_p1]   <= write_data[15:8];
                end
                `LS_WORD: begin
                    mem[base_addr] <= write_data[7:0];
                    mem[addr_p1]   <= write_data[15:8];
                    mem[addr_p2]   <= write_data[23:16];
                    mem[addr_p3]   <= write_data[31:24];
                end
                default: ;
            endcase
        end
    end

    // Combinational little-endian load with sign/zero extension
    wire [7:0] b0 = mem[base_addr];
    wire [7:0] b1 = mem[addr_p1];
    wire [7:0] b2 = mem[addr_p2];
    wire [7:0] b3 = mem[addr_p3];

    always @(*) begin
        if (mem_read) begin
            case (funct3)
                `LS_BYTE:  read_data = {{24{b0[7]}}, b0};
                `LS_HALF:  read_data = {{16{b1[7]}}, b1, b0};
                `LS_WORD:  read_data = {b3, b2, b1, b0};
                `LS_BYTEU: read_data = {24'b0, b0};
                `LS_HALFU: read_data = {16'b0, b1, b0};
                default:   read_data = 32'h0000_0000;
            endcase
        end else begin
            read_data = 32'h0000_0000;
        end
    end

endmodule
