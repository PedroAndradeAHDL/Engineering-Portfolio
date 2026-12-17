`timescale 1ns/1ps
module RootAdderCoder8Bits_tb();

	reg [7:0] A;
	reg [7:0] B;
	
	wire [7:0] A_Out;
	wire [7:0] B_Out;
	
	wire [7:0] A_OutView;
	wire [7:0] B_OutView;

	RootAdderCoder8Bits DUT
		(
			.A(A),
			.B(B),
			.OA(A_Out),
			.OB(B_Out),
			.A_Out(A_OutView),
			.B_Out(B_OutView)
		);
		
	initial
		begin	
		A = 8'b11111111;
		B = 8'b00001111;
		
		#10;
		
		$stop;
		end

endmodule 
