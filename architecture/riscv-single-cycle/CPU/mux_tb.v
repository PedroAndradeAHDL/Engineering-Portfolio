`timescale  1ns/1ps
module mux_tb();
    
    reg [7:0] a;
    reg [7:0] b;
    reg sel;

    wire [7:0] out;

    mux #(.N(8)) DUT
        (
            .a(a),
            .b(b),
            .sel(sel),

            .out(out)
        );

    initial
        begin
            a = 8'b11111111;
            b = 8'b00000000;

            sel = 0;

            #10;

            sel = 1;

            #10;

            $stop;
        end

endmodule 