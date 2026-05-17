`timescale 1ns/1ps

// =============================================================
// Immediate extension unit.
//
// The supported ARM-like instruction formats use three immediate
// encodings: rotated imm8 for data-processing, zero-extended imm12 for
// memory offsets, and signed imm24 shifted left by two for branches.
// =============================================================
module extend (
    input  wire [23:0] instr,
    input  wire [1:0]  immsrc,
    output reg  [31:0] extimm
);
    wire [31:0] imm8_32;
    wire [4:0]  rot;

    assign imm8_32 = {24'b0, instr[7:0]};
    assign rot     = {instr[11:8], 1'b0}; // rotation = rot_field * 2

    always @(*) begin
        case (immsrc)
            2'b00: begin
                // Data-processing immediate: rotate right an 8-bit value.
                if (rot == 5'b0)
                    extimm = imm8_32;
                else
                    extimm = (imm8_32 >> rot) | (imm8_32 << (32 - rot));
            end

            2'b01: begin
                // Memory offset immediate.
                extimm = {20'b0, instr[11:0]};
            end

            2'b10: begin
                // Branch offset: sign extend, then convert word offset to bytes.
                extimm = {{6{instr[23]}}, instr[23:0], 2'b00};
            end

            default: begin
                extimm = 32'b0;
            end
        endcase
    end
endmodule
