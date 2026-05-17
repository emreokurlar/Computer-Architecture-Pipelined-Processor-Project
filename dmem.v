`timescale 1ns/1ps

// =============================================================
// Data memory.
//
// Reads and writes happen on the negative edge. The MEM-stage pipeline
// register drives address/data after the positive edge, then the memory
// has a half cycle to respond before MEM/WB captures read data.
// =============================================================
module dmem #(parameter ADDR_WIDTH = 6) (
    input  wire        clk,
    input  wire        we,
    input  wire [31:0] addr,
    input  wire [31:0] wd,
    output reg  [31:0] rd
);

    // Force M9K Block RAM inference.
    (* ramstyle = "M9K" *) reg [31:0] mem [0:(1 << ADDR_WIDTH)-1];

    wire [ADDR_WIDTH-1:0] word_addr;
    assign word_addr = addr[ADDR_WIDTH+1:2];   // word-aligned address

    integer k;
    initial begin
        for (k = 0; k < (1 << ADDR_WIDTH); k = k + 1)
            mem[k] = 32'h00000000;
    end

    always @(negedge clk) begin
        if (we) begin
            mem[word_addr] <= wd;
        end
        // Synchronous read required for BRAM
        rd <= mem[word_addr]; 
    end

endmodule
