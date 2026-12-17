`timescale 1ns/1ps
module register_file_tb();

    reg clk;
    reg we3;
    reg [4:0] a1;
    reg [4:0] a2;
    reg [4:0] a3;
    reg [31:0] wd3;

    wire [31:0] rd1;
    wire [31:0] rd2;

    register_file DUT
        (
            .clk(clk),
            .we3(we3),
            .a1(a1),
            .a2(a2),
            .a3(a3),
            .wd3(wd3),

            .rd1(rd1),
            .rd2(rd2)
        );

    initial clk = 0;
    always #5 clk = ~clk;

    integer i;

    initial
        begin
            we3 = 1;

            // escrevendo em todos os registros
            for(i = 0; i < 32; i = i + 1)
                begin
                    a3 = i;
                    wd3 = i + 10;

                    @(posedge clk);
                end

            // lendo todos os registros
            for(i = 0; i < 32; i = i + 1)
                begin
                    a1 = i;
                    a2 = i;

                    @(posedge clk);
                end
            $stop;
        end

endmodule 