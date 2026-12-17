`timescale 1ns/1ps
module alu_tb();

    reg [31:0] a;
    reg [31:0] b;
    reg [2:0] op;

    wire [31:0] out;
    wire zero;

    alu DUT
        (
            .a(a),
            .b(b),
            .op(op),

            .out(out),
            .zero(zero)
        );

    initial
        begin
            // soma 
            a = 2;
            b = 2;
            op = 0;

            #10 if(out != (a + b)) $display("Erro1");

            // subtração
            op = 1;

            #10 if(out != (a - b)) $display("Erro2");

            // and
            a = 32'hfffffff0;
            b = 32'hffffffff;
            op = 2;

            #10 if(out != (a & b)) $display("Erro3");

            // or
            a = 32'hfffffff0;
            b = 32'hffffffff;
            op = 3;

            #10 if(out != (a | b)) $display("Erro4");

            // slt
            a = 10;
            b = 15;
            op = 4;

            #10 if(out != 1) $display("Erro5");

            // slt
            a = 10;
            b = 5;
            op = 4;

            #10 if(out != 0) $display("Erro6");

            // slt
            a = -10;
            b = -15;
            op = 4;

            #10 if(out != 0) $display("Erro7");
        end

endmodule 