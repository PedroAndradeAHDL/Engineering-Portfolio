module RootAdder
(
	input A,
	input B,
	
	output [1:0] S
);

	assign S[1] = A & B;
	assign S[0] = ~A + ~B;

endmodule 