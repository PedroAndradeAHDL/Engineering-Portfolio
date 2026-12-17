`timescale 1ns/1ps
module adder_tb();

    reg [31:0] a;
    reg [31:0] b;

    wire [31:0] out;

    adder DUT
        (
            .a(a),
            .b(b),

            .out(out)
        );


    integer i;
    integer erro;

    initial
        begin
            erro = 0;

            for(i = 0; i < 65535; i = i + 1)
                begin
                    {a, b} = i;
                    #10;

                    if(out != (a + b))
                        begin
                            $display("Erro\n");
                            erro = erro + 1;
                        end
                end
            $display("Teste finalizado.");
            $stop;
        end

endmodule 