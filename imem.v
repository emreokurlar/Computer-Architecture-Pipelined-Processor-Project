`timescale 1ns/1ps

// =============================================================
// Instruction memory.
//
// The ROM is read on the negative edge so the fetched instruction is
// stable before the IF/ID register samples it on the next positive edge.
// The ramstyle attribute guides Quartus toward Cyclone V M9K block RAMs.
// =============================================================
module imem (
    input  wire        clk,
    input  wire [31:0] addr,
    output reg  [31:0] instr
);

    // Force M9K Block RAM inference for ROM.
    (* ramstyle = "M9K" *) reg [31:0] rom [0:255]; 

    wire [7:0] word_addr;
    assign word_addr = addr[9:2];   // divide byte address by 4

    initial begin
        // Load the program image generated for the FPGA/simulation run.
        $readmemh("Instructions.hex", rom);
    end

    always @(negedge clk) begin
        instr <= rom[word_addr];
    end

endmodule
