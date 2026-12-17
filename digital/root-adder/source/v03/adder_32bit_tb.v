`timescale 1ns/1ps
module adder_32bit_tb;

    reg  [31:0] A, B;
    reg         Cin;
    wire [31:0] Sum;
    wire        Cout;

    adder_32bit DUT (
        .A(A), .B(B), .Cin(Cin),
        .Sum(Sum), .Cout(Cout)
    );
	 
	 
	 integer i;

    initial begin
	 /*
			A = 0;
			B = 0;
			Cin = 0;
	 
        for(i = 0; i < 65535; i = i + 1)
			begin
				{A[7:0], B[7:0]} = i;
				
				#75;
			end
*/


		  A = 32'h00000010; B = 32'h00000020; Cin = 0; #100;
        $display("A=%h B=%h -> Sum=%h Cout=%b", A, B, Sum, Cout);

        A = 32'hFFFFFFFF; B = 32'h00000001; Cin = 0; #100;
        $display("A=%h B=%h -> Sum=%h Cout=%b", A, B, Sum, Cout);

        A = 32'h12345678; B = 32'h87654321; Cin = 0; #100;
        $display("A=%h B=%h -> Sum=%h Cout=%b", A, B, Sum, Cout);


        $stop;
    end
endmodule