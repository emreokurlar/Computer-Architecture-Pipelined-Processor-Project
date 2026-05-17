`timescale 1ns/1ps

module top_level (
    input  wire        clk,
    input  wire        reset,
    input  wire [3:0]  dbg_reg_sel,
    input  wire        toggle_switch,
    output wire [31:0] dbg_reg_data,
    output wire [31:0] pc_out,

    output wire [6:0] hex0,
    output wire [6:0] hex1,
    output wire [6:0] hex2,
    output wire [6:0] hex3
);
    // Decode-stage instruction and controls.
    wire [31:0] instrD;
    wire [31:0] aluoutM, writedataM, readdataM;
    wire        regwriteD, memwriteD, memwriteM;
    wire        memtoregD, alusrcD, pcsD, blD, bxD;
    wire [1:0]  flagwD;
    wire [1:0]  immsrc, regsrc;
    wire [2:0]  alucontrol;

    wire [31:0] internal_dbg_out;
    assign internal_dbg_out = dbg_reg_data;

    // The controller only decodes the instruction in ID. The datapath
    // carries these controls through the pipe and condition-gates them in EX.
    controller ctrl (
        .op(instrD[27:26]),
        .funct(instrD[25:20]),
        .rd(instrD[15:12]),
        .flagw(flagwD),
        .pcs(pcsD),
        .regwrite(regwriteD),
        .memwrite(memwriteD),
        .memtoreg(memtoregD),
        .alusrc(alusrcD),
        .immsrc(immsrc),
        .regsrc(regsrc),
        .alucontrol(alucontrol),
        .bl_en(blD),
        .bx_en(bxD)
    );

    datapath dp (
        .clk(clk),
        .reset(reset),
        .flagwD(flagwD),
        .pcsD(pcsD),
        .regwriteD(regwriteD),
        .memwriteD(memwriteD),
        .memtoregD(memtoregD),
        .alusrcD(alusrcD),
        .immsrcD(immsrc),
        .regsrcD(regsrc),
        .alucontrolD(alucontrol),
        .blD(blD),
        .bxD(bxD),
        .readdataM(readdataM),
        .aluoutM(aluoutM),
        .writedataM(writedataM),
        .memwriteM(memwriteM),
        .instrD(instrD),
        .pcF(pc_out),
        .dbg_addr(dbg_reg_sel),
        .dbg_data(dbg_reg_data)
    );

    dmem d_mem (
        .clk(clk),
        .we(memwriteM),
        .addr(aluoutM),
        .wd(writedataM),
        .rd(readdataM)
    );

    // Four HEX displays show either the lower or upper half of the selected
    // debug register, controlled by the board switch.
    wire [15:0] display_data;
    assign display_data = toggle_switch ? internal_dbg_out[31:16] : internal_dbg_out[15:0];

    hex_to_7seg hex_digit0 (
        .hex_in(display_data[3:0]),
        .seg_out(hex0)
    );

    hex_to_7seg hex_digit1 (
        .hex_in(display_data[7:4]),
        .seg_out(hex1)
    );

    hex_to_7seg hex_digit2 (
        .hex_in(display_data[11:8]),
        .seg_out(hex2)
    );

    hex_to_7seg hex_digit3 (
        .hex_in(display_data[15:12]),
        .seg_out(hex3)
    );
endmodule
