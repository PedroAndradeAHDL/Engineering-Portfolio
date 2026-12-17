module RootAdderCoder8Bits
(
	input [7:0] A,
	input [7:0] B,
	
	output [7:0] OA,
	output [7:0] OB,
	
	output [7:0] A_Out,
	output [7:0] B_Out
);
	
	wire [3:0] A_OutAux;
	wire [3:0] B_OutAux;
	
	wire [7:0] OA_Aux;
	wire [7:0] OB_Aux;

	RootAdderCoder RootAdderCoder_inst00
		(
			 .A(A[3:0]),
			 .B(B[3:0]),
			 .A_Out(A_Out[3:0]),
			 .B_Out(B_Out[3:0])
		);

	RootAdderCoder RootAdderCoder_inst01
		(
			 .A(A[7:4]),
			 .B(B[7:4]),
			 .A_Out(A_Out[7:4]),
			 .B_Out(B_Out[7:4])
		);
		
	RootAdderCoder RootAdderCoder_inst02
		(
			 .A(A_Out[5:2]),
			 .B(B_Out[5:2]),
			 .A_Out(A_OutAux),
			 .B_Out(B_OutAux)
		);
		
	assign OA_Aux = {A_Out[7:6], A_OutAux, A_Out[1:0]};
	assign OB_Aux = {B_Out[7:6], B_OutAux, B_Out[1:0]};
		
	//estagio extra, necessario
	
	RootAdderCoder RootAdderCoder_inst03
		(
			 .A(OA_Aux[3:0]),
			 .B(OB_Aux[3:0]),
			 .A_Out(OA[3:0]),
			 .B_Out(OB[3:0])
		);
		
	RootAdderCoder RootAdderCoder_inst04
		(
			 .A(OA_Aux[7:4]),
			 .B(OB_Aux[7:4]),
			 .A_Out(OA[7:4]),
			 .B_Out(OB[7:4])
		);

		
endmodule 