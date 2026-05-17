`timescale 1ns/1ps

// =============================================================
// Five-stage pipelined datapath.
//
// Stages:
//   IF  - fetch instruction from instruction memory
//   ID  - decode, read register file, extend immediate
//   EX  - execute ALU operation and check ARM condition field
//   MEM - access data memory
//   WB  - write result back to the register file
//
// The FPGA memories are read on the negative edge. All pipeline
// registers are updated on the positive edge. This keeps the design
// synthesizable on Cyclone V block RAMs while giving memory outputs a
// half cycle to settle before the next pipeline register samples them.
// =============================================================
module datapath (
    input  wire        clk,
    input  wire        reset,

    // Raw decode controls generated from instrD by controller.v.
    input  wire [1:0]  flagwD,
    input  wire        pcsD,
    input  wire        regwriteD,
    input  wire        memwriteD,
    input  wire        memtoregD,
    input  wire        alusrcD,
    input  wire [1:0]  immsrcD,
    input  wire [1:0]  regsrcD,
    input  wire [2:0]  alucontrolD,
    input  wire        blD,
    input  wire        bxD,

    // Data memory interface. Address, write data, and write enable are
    // MEM-stage signals; read data is captured into the WB stage.
    input  wire [31:0] readdataM,
    output wire [31:0] aluoutM,
    output wire [31:0] writedataM,
    output wire        memwriteM,

    // Current decode-stage instruction is exported so the controller can
    // remain a small, separate combinational module.
    output wire [31:0] instrD,
    output wire [31:0] pcF,

    // Debug port reads the architectural register file.
    input  wire [3:0]  dbg_addr,
    output wire [31:0] dbg_data
);
    localparam [31:0] PIPE_NOP = 32'hFC000000; // Unsupported/NV instruction: decodes to no work.

    // Later-stage state is declared up front because decode and hazard logic
    // need the writeback and MEM destination registers for forwarding.
    reg         regwriteM;
    reg         memwriteM_reg;
    reg         memtoregM;
    reg  [3:0]  wa3M;
    reg  [31:0] aluoutM_reg;
    reg  [31:0] writedataM_reg;

    reg         regwriteW;
    reg         memtoregW;
    reg  [3:0]  wa3W;
    reg  [31:0] aluoutW;
    reg  [31:0] readdataW;

    // ---------------------------------------------------------
    // IF stage
    // ---------------------------------------------------------
    reg  [31:0] pcF_reg;
    wire [31:0] pcnextF;
    wire [31:0] pcplus4F;
    wire [31:0] pcplus8F;
    wire [31:0] instrF;
    wire        stallF;

    assign pcF      = pcF_reg;
    assign pcplus4F = pcF_reg + 32'd4;
    assign pcplus8F = pcF_reg + 32'd8;

    imem i_mem (
        .clk(clk),
        .addr(pcF_reg),
        .instr(instrF)
    );

    always @(posedge clk) begin
        if (reset)
            pcF_reg <= 32'b0;
        else if (!stallF)
            pcF_reg <= pcnextF;
    end

    // ---------------------------------------------------------
    // IF/ID pipeline register
    // ---------------------------------------------------------
    reg  [31:0] instrD_reg;
    reg  [31:0] pcplus4D_reg;
    reg  [31:0] pcplus8D_reg;
    wire        stallD;
    wire        flushD;

    assign instrD = instrD_reg;

    always @(posedge clk) begin
        if (reset || flushD) begin
            instrD_reg   <= PIPE_NOP;
            pcplus4D_reg <= 32'b0;
            pcplus8D_reg <= 32'b0;
        end else if (!stallD) begin
            instrD_reg   <= instrF;
            pcplus4D_reg <= pcplus4F;
            pcplus8D_reg <= pcplus8F;
        end
    end

    // ---------------------------------------------------------
    // ID stage
    // ---------------------------------------------------------
    wire [3:0]  ra1D;
    wire [3:0]  ra2D;
    wire [3:0]  wa3D;
    wire [31:0] rd1D;
    wire [31:0] rd2D;
    wire [31:0] extimmD;
    wire [31:0] resultW;

    assign ra1D = regsrcD[0] ? 4'd15        : instrD_reg[19:16];
    assign ra2D = regsrcD[1] ? instrD_reg[15:12] : instrD_reg[3:0];
    assign wa3D = blD       ? 4'd14        : instrD_reg[15:12];

    regfile rf (
        .clk(clk),
        .reset(reset),
        .we3(regwriteW),
        .ra1(ra1D),
        .ra2(ra2D),
        .wa3(wa3W),
        .wd3(resultW),
        .r15(pcplus8D_reg),
        .rd1(rd1D),
        .rd2(rd2D),
        .dbg_addr(dbg_addr),
        .dbg_data(dbg_data)
    );

    extend ext_u (
        .instr(instrD_reg[23:0]),
        .immsrc(immsrcD),
        .extimm(extimmD)
    );

    // ---------------------------------------------------------
    // ID/EX pipeline register
    // ---------------------------------------------------------
    reg  [1:0]  flagwE;
    reg         pcsE;
    reg         regwriteRawE;
    reg         memwriteRawE;
    reg         memtoregE;
    reg         alusrcE;
    reg  [2:0]  alucontrolE;
    reg         blE;
    reg         bxE;
    reg  [3:0]  condE;
    reg  [3:0]  ra1E;
    reg  [3:0]  ra2E;
    reg  [3:0]  wa3E;
    reg  [1:0]  shiftTypeE;
    reg  [4:0]  shiftAmountE;
    reg  [31:0] rd1E;
    reg  [31:0] rd2E;
    reg  [31:0] extimmE;
    reg  [31:0] pcplus4E;
    wire        flushE;

    always @(posedge clk) begin
        if (reset || flushE) begin
            flagwE        <= 2'b00;
            pcsE          <= 1'b0;
            regwriteRawE  <= 1'b0;
            memwriteRawE  <= 1'b0;
            memtoregE     <= 1'b0;
            alusrcE       <= 1'b0;
            alucontrolE   <= 3'b000;
            blE           <= 1'b0;
            bxE           <= 1'b0;
            condE         <= 4'b1110;
            ra1E          <= 4'b0000;
            ra2E          <= 4'b0000;
            wa3E          <= 4'b0000;
            shiftTypeE    <= 2'b00;
            shiftAmountE  <= 5'b00000;
            rd1E          <= 32'b0;
            rd2E          <= 32'b0;
            extimmE       <= 32'b0;
            pcplus4E      <= 32'b0;
        end else begin
            flagwE        <= flagwD;
            pcsE          <= pcsD;
            regwriteRawE  <= regwriteD;
            memwriteRawE  <= memwriteD;
            memtoregE     <= memtoregD;
            alusrcE       <= alusrcD;
            alucontrolE   <= alucontrolD;
            blE           <= blD;
            bxE           <= bxD;
            condE         <= instrD_reg[31:28];
            ra1E          <= ra1D;
            ra2E          <= ra2D;
            wa3E          <= wa3D;
            shiftTypeE    <= instrD_reg[6:5];
            shiftAmountE  <= instrD_reg[11:7];
            rd1E          <= rd1D;
            rd2E          <= rd2D;
            extimmE       <= extimmD;
            pcplus4E      <= pcplus4D_reg;
        end
    end

    // ---------------------------------------------------------
    // EX stage
    // ---------------------------------------------------------
    wire [1:0]  forwardAE;
    wire [1:0]  forwardBE;
    wire [31:0] srcAForwardedE;
    wire [31:0] writeDataForwardedE;
    wire [31:0] shiftedB_E;
    wire [31:0] srcB_E;
    wire [31:0] aluResultE;
    wire [31:0] aluOutForPipeE;
    wire [3:0]  aluFlagsE;
    wire        pcsrcCondE;
    wire        regwriteCondE;
    wire        memwriteCondE;
    wire        condexE;
    wire        branchTakenE;

    assign srcAForwardedE =
        (forwardAE == 2'b10) ? aluoutM :
        (forwardAE == 2'b01) ? resultW :
                                rd1E;

    assign writeDataForwardedE =
        (forwardBE == 2'b10) ? aluoutM :
        (forwardBE == 2'b01) ? resultW :
                                rd2E;

    shifter shift_u (
        .din(writeDataForwardedE),
        .sh(shiftTypeE),
        .shamt(shiftAmountE),
        .dout(shiftedB_E)
    );

    // BX uses the register value directly. Other register data-processing
    // operations use the shifted value; immediate instructions use extimmE.
    assign srcB_E = bxE ? writeDataForwardedE :
                    (alusrcE ? extimmE : shiftedB_E);

    alu alu_u (
        .a(srcAForwardedE),
        .b(srcB_E),
        .alucontrol(alucontrolE),
        .result(aluResultE),
        .flags(aluFlagsE)
    );

    condlogic cl (
        .clk(clk),
        .reset(reset),
        .cond(condE),
        .aluflagsIn(aluFlagsE),
        .flagw(flagwE),
        .pcs(pcsE),
        .regw(regwriteRawE),
        .memw(memwriteRawE),
        .pcsrc(pcsrcCondE),
        .regwrite(regwriteCondE),
        .memwrite(memwriteCondE),
        .condex(condexE)
    );

    // Branches, writes to PC, and BX all redirect fetch in the EX stage.
    assign branchTakenE  = pcsrcCondE | (bxE & condexE);
    assign pcnextF       = branchTakenE ? aluResultE : pcplus4F;
    assign aluOutForPipeE = blE ? pcplus4E : aluResultE;

    // ---------------------------------------------------------
    // Hazard unit
    // ---------------------------------------------------------
    hazard_unit hu (
        .ra1D(ra1D),
        .ra2D(ra2D),
        .ra1E(ra1E),
        .ra2E(ra2E),
        .wa3E(wa3E),
        .wa3M(wa3M),
        .wa3W(wa3W),
        .regwriteM(regwriteM),
        .regwriteW(regwriteW),
        .memtoregE(memtoregE),
        .branchTakenE(branchTakenE),
        .stallF(stallF),
        .stallD(stallD),
        .flushD(flushD),
        .flushE(flushE),
        .forwardAE(forwardAE),
        .forwardBE(forwardBE)
    );

    // ---------------------------------------------------------
    // EX/MEM pipeline register
    // ---------------------------------------------------------
    assign memwriteM = memwriteM_reg;
    assign aluoutM   = aluoutM_reg;
    assign writedataM = writedataM_reg;

    always @(posedge clk) begin
        if (reset) begin
            regwriteM      <= 1'b0;
            memwriteM_reg  <= 1'b0;
            memtoregM      <= 1'b0;
            wa3M           <= 4'b0000;
            aluoutM_reg    <= 32'b0;
            writedataM_reg <= 32'b0;
        end else begin
            regwriteM      <= regwriteCondE;
            memwriteM_reg  <= memwriteCondE;
            memtoregM      <= memtoregE;
            wa3M           <= wa3E;
            aluoutM_reg    <= aluOutForPipeE;
            writedataM_reg <= writeDataForwardedE;
        end
    end

    // ---------------------------------------------------------
    // MEM/WB pipeline register
    // ---------------------------------------------------------
    assign resultW = memtoregW ? readdataW : aluoutW;

    always @(posedge clk) begin
        if (reset) begin
            regwriteW <= 1'b0;
            memtoregW <= 1'b0;
            wa3W      <= 4'b0000;
            aluoutW   <= 32'b0;
            readdataW <= 32'b0;
        end else begin
            regwriteW <= regwriteM;
            memtoregW <= memtoregM;
            wa3W      <= wa3M;
            aluoutW   <= aluoutM_reg;
            readdataW <= readdataM;
        end
    end
endmodule
