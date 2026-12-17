module RootAdder_v00
(
	input [31:0] A,
	input [31:0] B,
	
	output [32:0] S
);

	wire [63:0] aux;
	
	//a quantidade de wires é dado por: (numero de bits do aux - 2)/2
	//neste caso 3
	wire [1:0] _12;
	wire [1:0] _34;
	wire [1:0] _56;
	wire [1:0] _78;
	wire [1:0] _910;
	wire [1:0] _1112;
	wire [1:0] _1314;
	wire [1:0] _1516;
	wire [1:0] _1718;
	wire [1:0] _1920;
	wire [1:0] _2122;
	wire [1:0] _2324;
	wire [1:0] _2526;
	wire [1:0] _2728;
	wire [1:0] _2930;
	wire [1:0] _3132;
	wire [1:0] _3334;
	wire [1:0] _3536;
	wire [1:0] _3738;
	wire [1:0] _3940;
	wire [1:0] _4142;
	wire [1:0] _4344;
	wire [1:0] _4546;
	wire [1:0] _4748;
	wire [1:0] _4950;
	wire [1:0] _5152;
	wire [1:0] _5354;
	wire [1:0] _5556;
	wire [1:0] _5758;
	wire [1:0] _5960;
	wire [1:0] _6162;

	//assigns dos wires aux
	assign _12   = aux[2:1];
	assign _34   = aux[4:3];
	assign _56   = aux[6:5];
	assign _78   = aux[8:7];
	assign _910  = aux[10:9];
	assign _1112 = aux[12:11];
	assign _1314 = aux[14:13];
	assign _1516 = aux[16:15];
	assign _1718 = aux[18:17];
	assign _1920 = aux[20:19];
	assign _2122 = aux[22:21];
	assign _2324 = aux[24:23];
	assign _2526 = aux[26:25];
	assign _2728 = aux[28:27];
	assign _2930 = aux[30:29];
	assign _3132 = aux[32:31];
	assign _3334 = aux[34:33];
	assign _3536 = aux[36:35];
	assign _3738 = aux[38:37];
	assign _3940 = aux[40:39];
	assign _4142 = aux[42:41];
	assign _4344 = aux[44:43];
	assign _4546 = aux[46:45];
	assign _4748 = aux[48:47];
	assign _4950 = aux[50:49];
	assign _5152 = aux[52:51];
	assign _5354 = aux[54:53];
	assign _5556 = aux[56:55];
	assign _5758 = aux[58:57];
	assign _5960 = aux[60:59];
	assign _6162 = aux[62:61];

	
	//extremidades sempre copiadas
	assign S[32] = aux[63];
	assign S[0] = aux[0];
	
	//ternarios
	assign S[1]  = (_12   == 2'b00) ? 1'b0 : 1'b1;
	assign S[2]  = (_34   == 2'b00) ? 1'b0 : 1'b1;
	assign S[3]  = (_56   == 2'b00) ? 1'b0 : 1'b1;
	assign S[4]  = (_78   == 2'b00) ? 1'b0 : 1'b1;
	assign S[5]  = (_910  == 2'b00) ? 1'b0 : 1'b1;
	assign S[6]  = (_1112 == 2'b00) ? 1'b0 : 1'b1;
	assign S[7]  = (_1314 == 2'b00) ? 1'b0 : 1'b1;
	assign S[8]  = (_1516 == 2'b00) ? 1'b0 : 1'b1;
	assign S[9]  = (_1718 == 2'b00) ? 1'b0 : 1'b1;
	assign S[10] = (_1920 == 2'b00) ? 1'b0 : 1'b1;
	assign S[11] = (_2122 == 2'b00) ? 1'b0 : 1'b1;
	assign S[12] = (_2324 == 2'b00) ? 1'b0 : 1'b1;
	assign S[13] = (_2526 == 2'b00) ? 1'b0 : 1'b1;
	assign S[14] = (_2728 == 2'b00) ? 1'b0 : 1'b1;
	assign S[15] = (_2930 == 2'b00) ? 1'b0 : 1'b1;
	assign S[16] = (_3132 == 2'b00) ? 1'b0 : 1'b1;
	assign S[17] = (_3334 == 2'b00) ? 1'b0 : 1'b1;
	assign S[18] = (_3536 == 2'b00) ? 1'b0 : 1'b1;
	assign S[19] = (_3738 == 2'b00) ? 1'b0 : 1'b1;
	assign S[20] = (_3940 == 2'b00) ? 1'b0 : 1'b1;
	assign S[21] = (_4142 == 2'b00) ? 1'b0 : 1'b1;
	assign S[22] = (_4344 == 2'b00) ? 1'b0 : 1'b1;
	assign S[23] = (_4546 == 2'b00) ? 1'b0 : 1'b1;
	assign S[24] = (_4748 == 2'b00) ? 1'b0 : 1'b1;
	assign S[25] = (_4950 == 2'b00) ? 1'b0 : 1'b1;
	assign S[26] = (_5152 == 2'b00) ? 1'b0 : 1'b1;
	assign S[27] = (_5354 == 2'b00) ? 1'b0 : 1'b1;
	assign S[28] = (_5556 == 2'b00) ? 1'b0 : 1'b1;
	assign S[29] = (_5758 == 2'b00) ? 1'b0 : 1'b1;
	assign S[30] = (_5960 == 2'b00) ? 1'b0 : 1'b1;
	assign S[31] = (_6162 == 2'b00) ? 1'b0 : 1'b1;

	
	genvar i;
	
	generate
		for(i = 0; i < 32; i = i + 1)
			begin : NEW_SUM_GEN
			
				NewSum NewSum_inst_00 ( .A(A[i]),  .B(B[i]),  .S(aux[(2*i)+1:(2*i)]));
				
			end
	endgenerate 

endmodule 