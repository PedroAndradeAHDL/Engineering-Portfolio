`timescale 1ns/1ps
module control_tb();

    reg [6:0] op;
    reg [2:0] funtc3;
    reg funct7;
    reg zero;

    wire PCSrc;
    wire ResultSrc;
    wire MemWrite;
    wire [2:0] ALUControl;
    wire ALUSrc;
    wire [1:0] ImmSrc;
    wire RegWrite;

    control DUT
        (
            .op(op),
            .funtc3(funtc3),
            .funct7(funct7),
            .zero(zero),

            .PCSrc(PCSrc),
            .ResultSrc(ResultSrc),
            .MemWrite(MemWrite),
            .ALUControl(ALUControl),
            .ALUSrc(ALUSrc),
            .ImmSrc(ImmSrc),
            .RegWrite(RegWrite)
        );

    initial
        begin
            // lw
            op = 7'b0000011;

            #10 if({RegWrite, ALUSrc, ResultSrc, PCSrc, MemWrite, ALUControl, ImmSrc} != 10'b1110000000) $display("Erro 1\n");

            // sw
            op = 7'b0100011;

            #10 if({ImmSrc, ALUSrc, MemWrite, RegWrite, ResultSrc, PCSrc, ALUControl} != 10'b0111000000) $display("Erro 2\n");

            // B-type
            op = 7'b1100011;
            zero = 1'b1;

            #10 if({ImmSrc, PCSrc, ALUControl, ALUSrc, MemWrite, RegWrite, ResultSrc} != 10'b1010010000) $display("Erro 3\n");

            // B-type sem o zero
            zero = 1'b0;

            #10 if({ImmSrc, PCSrc, ALUControl, ALUSrc, MemWrite, RegWrite, ResultSrc} != 10'b0) $display("Erro 4\n");

            // R-type: add
            op = 7'b0110011;
            funtc3 = 3'b000;

            #10 if({RegWrite, ImmSrc, PCSrc, ALUControl, ALUSrc, MemWrite, ResultSrc} != 10'b1000000000) $display("Erro 5\n");

            // R-type: sub
            op = 7'b0110011;
            funtc3 = 3'b001;

            #10 if({RegWrite, ALUControl, ImmSrc, PCSrc, ALUSrc, MemWrite, ResultSrc} != 10'b1001000000) $display("Erro 6\n");


            // R-type: and
            op = 7'b0110011;
            funtc3 = 3'b010;

            #10 if({RegWrite, ALUControl, ImmSrc, PCSrc, ALUSrc, MemWrite, ResultSrc} != 10'b1010000000) $display("Erro 7\n");

            // R-type: or
            op = 7'b0110011;
            funtc3 = 3'b011;

            #10 if({RegWrite, ALUControl, ImmSrc, PCSrc, ALUSrc, MemWrite, ResultSrc} != 10'b1011000000) $display("Erro 8\n");


            // R-type: slt
            op = 7'b0110011;
            funtc3 = 3'b100;

            #10 if({RegWrite, ALUControl, ImmSrc, PCSrc, ALUSrc, MemWrite, ResultSrc} != 10'b1100000000) $display("Erro 9\n");
            $stop;
        end

endmodule 