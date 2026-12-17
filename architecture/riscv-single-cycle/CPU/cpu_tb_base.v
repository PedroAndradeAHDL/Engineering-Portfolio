`timescale 1ns/1ps
module cpu_tb_base();

    reg clk;
    reg rst;

    wire [31:0] Result_Wire;

    cpu DUT
        (
            .clk(clk),
            .rst(rst),
            
            .Result_Wire(Result_Wire)
        );

    initial clk = 0;
    always #5 clk = ~clk;

    initial
        begin
            rst = 1; #1 rst = 0; #1 rst = 1;

            repeat (8) @(posedge clk);
            $stop;
        end

endmodule
