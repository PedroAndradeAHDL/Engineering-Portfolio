`timescale 1ns/1ps
module FullRootAdder_tb();
//esse testbench tbm serve para a versao parametrizada, obviamente

    reg  [31:0] A, B;
    wire [32:0] S;
	 
	 wire [31:0] S_RippleCarry;
	 
	 //wire [31:0] A_Out;
	 //wire [31:0] B_Out;
	 
	 wire [63:0] vet;
	 wire [31:0] S_CSA;

    FullRootAdder DUT 
		 (
			  .A(A), 
			  .B(B),
			  .S(S),
			  .S_RippleCarry(S_RippleCarry),
			  .aux(vet),
			  .S_CSA(S_CSA)
			  //.A_Out(A_Out),
			  //.B_Out(B_Out)
		 );

	 
    integer i;
    integer aux;
	 integer naux;
	 
    initial 
		 begin
				//A = 32'hffffffff;
				//B = 32'hffffffff;
				
				
				//teste 01
				
			  A = 32'h00000010; B = 32'h00000020; #100;

			  A = 32'hFFFFFFFF; B = 32'h00000001; #100;

			  A = 32'h12345678; B = 32'h87654321; #100;
			  
			  #500;
		 
			  aux = 0;
			  naux = 0;
			  A = 0;
			  B = 0;
			
			  for(i = 0; i < 65536; i = i + 1) 
				  begin
						{A[7:0], B[7:0]} = i;
						
						#50;
						
						if(S != (A + B)) 
							begin
								aux = aux + 1;
								$display("A = %b\nB = %b \n S = %b \n S ripple carry = %b \n vet: %b \n", A, B, S, S_RippleCarry, vet);
							end
						naux = naux + 1;
				  end
				
			  $display("%d erros		%d somas realizadas", aux, naux);

			
		
			  //#50
			  
			  $stop;
		 end
endmodule
