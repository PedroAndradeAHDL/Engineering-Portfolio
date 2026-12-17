`timescale 1ns/1ps
module sign_extender_tb();

    reg [24:0] in;
    reg [1:0] typeMount;

    wire [31:0] out;

    sign_extender DUT
        (
            .in(in),
            .typeMount(typeMount),

            .out(out)
        );

    /*
        para cada tipo, respectivamente: 

        1111111111000100101000110 = 0xFFFFFFFC
        0000000001100100101001000 = 0x00000008
        1111111001000010000010101 = 0xFFFFFFF4
    */

    initial
        begin
            // I type
            in = 25'b1111111111000100101000110;
            typeMount = 0;
            #1 if(out != 32'hfffffffc) $display("Erro\n");

            #10;

            // S type
            in = 25'b0000000001100100101001000;
            typeMount = 1;
            #1 if(out != 32'h00000008) $display("Erro\n");

            #10;

            // B type
            in = 25'b1111111001000010000010101;
            typeMount = 2;
            #1 if(out != 32'hfffffff4) $display("Erro\n");

            #10;
            $stop;
        end

endmodule 