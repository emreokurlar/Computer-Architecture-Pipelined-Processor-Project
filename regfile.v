`timescale 1ns/1ps

// =============================================================
// Register file.
//
// R0-R14 are stored in FPGA registers. R15 is the architectural PC view
// supplied by the datapath as PC+8, matching the lab CPU convention.
// =============================================================
module regfile (
    input  wire        clk,
    input  wire        reset,
    input  wire        we3,
    input  wire [3:0]  ra1,
    input  wire [3:0]  ra2,
    input  wire [3:0]  wa3,
    input  wire [31:0] wd3,
    input  wire [31:0] r15,       // Stage-local PC+8 value from the datapath.
    output wire [31:0] rd1,
    output wire [31:0] rd2,
    input  wire [3:0]  dbg_addr,
    output wire [31:0] dbg_data
);
    // R15 is not physically stored; reads of R15 use the r15 input instead.
    reg [31:0] rf [0:14];

    integer k;

    // Writes only update ordinary registers. Instructions that target PC
    // redirect fetch through the datapath instead of storing into rf[15].
    always @(posedge clk) begin
        if (reset) begin
            for (k = 0; k < 15; k = k + 1)
                rf[k] <= 32'b0;
        end else if (we3 && (wa3 != 4'd15)) begin
            rf[wa3] <= wd3;
        end
    end

    // Combinational reads keep the ID stage simple. PC reads use the
    // stage-local PC+8 value latched with the instruction.
    assign rd1      = (ra1 == 4'd15)      ? r15 : rf[ra1];
    assign rd2      = (ra2 == 4'd15)      ? r15 : rf[ra2];
    assign dbg_data = (dbg_addr == 4'd15) ? r15 : rf[dbg_addr];
endmodule
