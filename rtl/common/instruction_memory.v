// ============================================================================
// Module: instruction_memory
// Description: Parameterized word-addressed combinational instruction ROM
//              initialized from a Verilog hex file via $readmemh.
// ============================================================================

module instruction_memory #(
    parameter DEPTH_WORDS = 1024,
    parameter ADDR_WIDTH  = 10,
    parameter INIT_FILE   = ""
) (
    input  wire [31:0] addr,
    output wire [31:0] inst
);

    reg [31:0] mem [0:DEPTH_WORDS-1];
`ifndef SYNTHESIS
    integer i;
    initial begin
        for (i = 0; i < DEPTH_WORDS; i = i + 1) begin
            mem[i] = 32'h0000_0013; // NOP
        end
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end
`endif

    // Word-aligned index (ignore lowest 2 byte-offset bits)
    wire [ADDR_WIDTH-1:0] word_addr = addr[ADDR_WIDTH+1:2];
    assign inst = mem[word_addr];

endmodule
