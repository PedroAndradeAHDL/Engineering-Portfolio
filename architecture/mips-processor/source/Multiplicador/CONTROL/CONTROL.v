module CONTROL (
	input Clk, K, St, M, rst,
	output reg Idle, Done, Load, Sh, Ad,
	output reg [1:0] state
);
	//declarando o registro de estado
	//reg [1:0] state;
	
	//definindo os parametros de estado
	parameter S0 = 0, S1 = 1, S2 = 2, S3 = 3; 
	
	//determina a saida com base no estado e nas entradas
	always@(posedge Clk or negedge rst or posedge K)
		begin
			if(~rst)
				begin
					//definindo o estado inicial da maquina de estado
					state <= S0;
					Done <= 1;
					Idle <= 0;
					Load <= 0;
					Sh <= 0;
					Ad <= 0;
				end else if(K)
								begin
									Idle <= 0;
									Done <= 1;
									Load <= 0;
									Sh <= 0;
									Ad <= 0;
									state <= S0;
								end else
										begin
											//definindo estados iniciais de registros
											Idle <= 0;
											Done <= Done;
											Load <= 0;
											Sh <= 0;
											Ad <= 0;																		
											case(state)
													S0:
														begin
															Idle <= 1;
															
															if(St)
																begin
																	Load <= 1;
																	Done <= 0;
																	state <= S1;
																end else state <= state;
														end
													S1:
														begin
															if(M & ~Idle)
																begin
																	Ad <=1;
																	state <= S2;
																end else state <= S2;
														end
													S2:
														begin
															Sh <= 1;
															
															if(K) state <= S3; else state <= S1;
														end
													S3: 
														begin
															Done <= 1;
															state <= S0;
														end
												endcase 
										end

		end
		

endmodule
