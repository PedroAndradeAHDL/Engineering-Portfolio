`timescale 1ns/1ps
module pc_reg_tb();

    reg [31:0] in;
    reg clk;

    wire [31:0] out;

    pc_reg DUT
        (
            .in(in),
            .clk(clk),

            .out(out)
        );

    initial clk = 0;

    always #5 clk = ~clk;

    initial
        begin
            in = 32'hffffffff;

            #10;

            in = 0;

            #10;

            $stop;
        end

endmodule