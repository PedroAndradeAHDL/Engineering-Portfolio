`timescale 1ns/1ps
module data_memory_tb();

    reg clk;
    reg we;
    reg [31:0] addr;
    reg [31:0] wd;
    reg [2:0] type;

    wire [31:0] rd;

    data_memory DUT
        (
            .clk(clk),
            .we(we),
            .addr(addr),
            .wd(wd),
            .type(type),

            .rd(rd)
        );

    initial clk = 0;
    always #5 clk = ~clk;

    initial
        begin
            // escrevendo word 
            we = 1;
            wd = 32'hffffffff;
            addr = 32'h0;
            type = 3'b010;

            @(posedge clk);

            wd = 32'haaaaaaaa;
            addr = 32'h4;

            @(posedge clk);
            @(posedge clk);

            // lendo word
            we = 0;
            addr = 32'h0;

            @(posedge clk);
            // lendo half word unsigned
            type = 3'b101;

            @(posedge clk);
            // lendo byte unsigned
            type = 3'b100;

            @(posedge clk);
            // lendo byte signed
            type = 3'b000;

            @(posedge clk);
            // lendo half word signed
            type = 3'b001;

            @(posedge clk);
            
            addr = 32'h4;

            @(posedge clk);
            @(posedge clk);

            $stop;
        end

endmodule 