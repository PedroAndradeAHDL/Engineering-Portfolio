`timescale 1ns/1ps
module data_memory_tb();

    reg clk;
    reg we;
    reg [31:0] addr;
    reg [31:0] wd;

    wire [31:0] rd;

    data_memory DUT
        (
            .clk(clk),
            .we(we),
            .addr(addr),
            .wd(wd),

            .rd(rd)
        );

    initial clk = 0;
    always #5 clk = ~clk;

    initial
        begin
            // escrevendo
            we = 1;
            wd = 32'hffffffff;
            addr = 32'h0;

            @(posedge clk);

            wd = 32'haaaaaaaa;
            addr = 32'h4;

            @(posedge clk);
            @(posedge clk);

            // lendo
            we = 0;
            addr = 32'h0;

            @(posedge clk);
            
            addr = 32'h4;

            @(posedge clk);
            @(posedge clk);

            $stop;
        end

endmodule 