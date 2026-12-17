module FullRootAdder
(
	input [31:0] A,
	input [31:0] B,
	
	output [32:0] S,
	output [31:0] S_RippleCarry,
	output [31:0] S_SignedAdder,
	output [31:0] S_CSA,
	output [63:0] aux
);

	RootAdderParam RootAdderParam_inst00
		(
			.A(A),
			.B(B),
			.S(S),
			.aux(aux)
		);
		
	parameterized_csa #(.WIDTH(32)) parameterized_csa_inst00
		(
			.A(A),
			.B(B),
			.Cin(1'b0),
			.Sum(S_CSA)
		);
			
		
	//comparativo com ripple carry adder
	
	adder_32bit DUT02
		(
			.A(A),
			.B(B),
			.Sum(S_RippleCarry)
		);
		

endmodule 