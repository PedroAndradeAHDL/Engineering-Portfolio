`timescale 1ns/1ps
module RootAdderCoder_tb();

	reg [7:0] A;
	reg [7:0] B;
	
	wire [7:0] A_Out;
	wire [7:0] B_Out;

	wire [7:0] Camada01_A;
	wire [7:0] Camada01_B;
	
	wire [7:0] Camada02_A;
	wire [7:0] Camada02_B;
	
	wire [7:0] Camada03_A;
	wire [7:0] Camada03_B;
	
	RootAdderCoder DUT00
		(
			.A(A),
			.B(B),
			.A_Out(A_Out),
			.B_Out(B_Out),
			.Camada01_A(Camada01_A),
			.Camada01_B(Camada01_B),
			.Camada02_A(Camada02_A),
			.Camada02_B(Camada02_B),
			.Camada03_A(Camada03_A),
			.Camada03_B(Camada03_B)
		);
		
	initial
		begin	
			A = 8'b11111101;
			B = 8'b10001010;
			
			#200;
			
			$stop;
		end

endmodule 