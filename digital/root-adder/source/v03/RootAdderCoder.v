module RootAdderCoder #(parameter N = 8)
(
	input [(N-1):0] A,
	input [(N-1):0] B,
	
	output [(N-1):0] A_Out,
	output [(N-1):0] B_Out

	//output reg [(N-1):0] Camada01_A,
	//output reg [(N-1):0] Camada01_B,
	
	//output reg [(N-1):0] Camada02_A,
	//output reg [(N-1):0] Camada02_B,
	
	//output reg [(N-1):0] Camada03_A,
	//output reg [(N-1):0] Camada03_B
);

	reg [(N-1):0] Camada01_A;
	reg [(N-1):0] Camada01_B;
	
	reg [(N-1):0] Camada02_A;
	reg [(N-1):0] Camada02_B;
	
	reg [(N-1):0] Camada03_A;
	reg [(N-1):0] Camada03_B;
	
	reg [(N-1):0] Camada04_A;
	reg [(N-1):0] Camada04_B;
	
	reg [(N-1):0] Camada05_A;
	reg [(N-1):0] Camada05_B;

	reg [(N-1):0] Camada06_A;
	reg [(N-1):0] Camada06_B;
	
	genvar i;
	
	generate
		//camada 01 pra N bits
		for(i = 0; i < N; i = i + 2)
			begin : CAMADA01
				always@(*)
					begin
						if(((A[(i+1):i] == 2'b11) && (B[(i+1):i] == 2'b01)) || ((B[(i+1):i] == 2'b11) && (A[(i+1):i] == 2'b01)))
							begin
								Camada01_A[(i+1):i] = 2'b10;
								Camada01_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada01_A[(i+1):i] = A[(i+1):i];
										Camada01_B[(i+1):i] = B[(i+1):i];
									end
					end
			end
			
			
		//camada 02 pra N bits
		for(i = 1; i < (N-1); i = i + 2)
			begin : CAMADA02
				always@(*)
					begin
						//copia os termos das extremidades
						Camada02_A[0] = Camada01_A[0];
						Camada02_A[N-1] = Camada01_A[N-1];
						
						Camada02_B[0] = Camada01_B[0];
						Camada02_B[N-1] = Camada01_B[N-1];
						
						if(((Camada01_A[(i+1):i] == 2'b11) && (Camada01_B[(i+1):i] == 2'b01)) || ((Camada01_B[(i+1):i] == 2'b11) && (Camada01_A[(i+1):i] == 2'b01)))
							begin
								Camada02_A[(i+1):i] = 2'b10;
								Camada02_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada02_A[(i+1):i] = Camada01_A[(i+1):i];
										Camada02_B[(i+1):i] = Camada01_B[(i+1):i];
									end
					end
			end
			
			
		//camada 03 pra N bits
		for(i = 0; i < N; i = i + 2)
			begin : CAMADA03
				always@(*)
					begin
						if(((Camada02_A[(i+1):i] == 2'b11) && (Camada02_B[(i+1):i] == 2'b01)) || ((Camada02_B[(i+1):i] == 2'b11) && (Camada02_A[(i+1):i] == 2'b01)))
							begin
								Camada03_A[(i+1):i] = 2'b10;
								Camada03_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada03_A[(i+1):i] = Camada02_A[(i+1):i];
										Camada03_B[(i+1):i] = Camada02_B[(i+1):i];
									end
					end
			end
			
			
		//camada 04 pra N bits
		for(i = 1; i < (N-1); i = i + 2)
			begin : CAMADA04
				always@(*)
					begin
						//copia os termos das extremidades
						Camada04_A[0] = Camada03_A[0];
						Camada04_A[N-1] = Camada03_A[N-1];
						
						Camada04_B[0] = Camada03_B[0];
						Camada04_B[N-1] = Camada03_B[N-1];
						
						if(((Camada03_A[(i+1):i] == 2'b11) && (Camada03_B[(i+1):i] == 2'b01)) || ((Camada03_B[(i+1):i] == 2'b11) && (Camada03_A[(i+1):i] == 2'b01)))
							begin
								Camada04_A[(i+1):i] = 2'b10;
								Camada04_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada04_A[(i+1):i] = Camada03_A[(i+1):i];
										Camada04_B[(i+1):i] = Camada03_B[(i+1):i];
									end
					end
			end
			
			
		//camada 05 pra N bits
		for(i = 0; i < N; i = i + 2)
			begin : CAMADA05
				always@(*)
					begin
						if(((Camada04_A[(i+1):i] == 2'b11) && (Camada04_B[(i+1):i] == 2'b01)) || ((Camada04_B[(i+1):i] == 2'b11) && (Camada04_A[(i+1):i] == 2'b01)))
							begin
								Camada05_A[(i+1):i] = 2'b10;
								Camada05_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada05_A[(i+1):i] = Camada04_A[(i+1):i];
										Camada05_B[(i+1):i] = Camada04_B[(i+1):i];
									end
					end
			end
			
			
		//camada 06 pra N bits
		for(i = 1; i < (N-1); i = i + 2)
			begin : CAMADA06
				always@(*)
					begin
						//copia os termos das extremidades
						Camada06_A[0] = Camada05_A[0];
						Camada06_A[N-1] = Camada05_A[N-1];
						
						Camada06_B[0] = Camada05_B[0];
						Camada06_B[N-1] = Camada05_B[N-1];
						
						if(((Camada05_A[(i+1):i] == 2'b11) && (Camada05_B[(i+1):i] == 2'b01)) || ((Camada05_B[(i+1):i] == 2'b11) && (Camada05_A[(i+1):i] == 2'b01)))
							begin
								Camada06_A[(i+1):i] = 2'b10;
								Camada06_B[(i+1):i] = 2'b10;
							end else
									begin
										Camada06_A[(i+1):i] = Camada05_A[(i+1):i];
										Camada06_B[(i+1):i] = Camada05_B[(i+1):i];
									end
					end
			end
		endgenerate
		
		
		
		
		assign A_Out = Camada06_A;
		assign B_Out = Camada06_B;

endmodule 
