`timescale 1ns/1ps
module SignedDigitAdder32_tb();

    reg  [31:0] A, B;
    wire [31:0] S;

    SignedDigitAdder32 DUT (
        .A(A), .B(B),
        .S(S)
    );

    initial begin
        A = 32'h00000010; B = 32'h00000020; #100;

        A = 32'hFFFFFFFF; B = 32'h00000001; #100;

        A = 32'h12345678; B = 32'h87654321; #100;

        $finish;
    end

endmodule
