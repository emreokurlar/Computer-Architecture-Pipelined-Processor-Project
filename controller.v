`timescale 1ns/1ps

// =============================================================
// Decode-stage controller for the pipelined CPU.
//
// This module is intentionally combinational. It decodes the
// instruction in the ID stage and sends raw control signals into
// the ID/EX pipeline register. Condition checking is performed later
// in the EX stage, where the ALU flags for conditional execution live.
// =============================================================
module controller (
    input  wire [1:0]  op,
    input  wire [5:0]  funct,
    input  wire [3:0]  rd,
    output wire [1:0]  flagw,
    output wire        pcs,
    output wire        regwrite,
    output wire        memwrite,
    output wire        memtoreg,
    output wire        alusrc,
    output wire [1:0]  immsrc,
    output wire [1:0]  regsrc,
    output wire [2:0]  alucontrol,
    output wire        bl_en,
    output wire        bx_en
);
    decoder dec (
        .op(op),
        .funct(funct),
        .rd(rd),
        .flagw(flagw),
        .pcs(pcs),
        .regw(regwrite),
        .memw(memwrite),
        .memtoreg(memtoreg),
        .alusrc(alusrc),
        .immsrc(immsrc),
        .regsrc(regsrc),
        .alucontrol(alucontrol),
        .bl_en(bl_en),
        .bx_en(bx_en)
    );
endmodule
