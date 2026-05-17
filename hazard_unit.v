`timescale 1ns/1ps

// =============================================================
// Pipeline hazard unit.
//
// Local responsibility:
//   * Forward ALU inputs from MEM/WB when possible.
//   * Stall one cycle for load-use hazards, because load data is only
//     available after the MEM-stage memory read.
//   * Flush wrong-path instructions when the EX stage redirects the PC.
// =============================================================
module hazard_unit (
    input  wire [3:0] ra1D,
    input  wire [3:0] ra2D,
    input  wire [3:0] ra1E,
    input  wire [3:0] ra2E,
    input  wire [3:0] wa3E,
    input  wire [3:0] wa3M,
    input  wire [3:0] wa3W,
    input  wire       regwriteM,
    input  wire       regwriteW,
    input  wire       memtoregE,
    input  wire       branchTakenE,
    output wire       stallF,
    output wire       stallD,
    output wire       flushD,
    output wire       flushE,
    output reg  [1:0] forwardAE,
    output reg  [1:0] forwardBE
);
    wire match1D_E;
    wire match2D_E;
    wire loadUseStall;

    // Register 15 is the architectural PC view, not a physical register-file
    // entry. Do not forward or stall on it.
    assign match1D_E   = (wa3E != 4'd15) && (wa3E == ra1D);
    assign match2D_E   = (wa3E != 4'd15) && (wa3E == ra2D);
    assign loadUseStall = memtoregE && (match1D_E || match2D_E);

    assign stallF = loadUseStall;
    assign stallD = loadUseStall;
    assign flushD = branchTakenE;
    assign flushE = loadUseStall | branchTakenE;

    always @(*) begin
        // 00: use ID/EX register value
        // 01: forward writeback result
        // 10: forward MEM-stage ALU/link result
        if ((ra1E != 4'd15) && regwriteM && (wa3M != 4'd15) && (wa3M == ra1E))
            forwardAE = 2'b10;
        else if ((ra1E != 4'd15) && regwriteW && (wa3W != 4'd15) && (wa3W == ra1E))
            forwardAE = 2'b01;
        else
            forwardAE = 2'b00;

        if ((ra2E != 4'd15) && regwriteM && (wa3M != 4'd15) && (wa3M == ra2E))
            forwardBE = 2'b10;
        else if ((ra2E != 4'd15) && regwriteW && (wa3W != 4'd15) && (wa3W == ra2E))
            forwardBE = 2'b01;
        else
            forwardBE = 2'b00;
    end
endmodule
