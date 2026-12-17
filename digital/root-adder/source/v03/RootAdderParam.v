module RootAdderParam #(parameter N = 32)
(
	input [N-1:0] A,
	input [N-1:0] B,
	
	output reg [N:0] S,
	output wire [(2*N)-1:0] aux
);

	genvar i;
	
	wire [(2*N)-2:0] extract;
	
	always@(*)
		begin
			S[0] = aux[0];
						
			if({extract[((2*N)-2)], extract[(2*N)-3], extract[(2*N)-4], extract[(2*N)-5]} == 4'b1011) S[N] = ~(aux[(2*N)-1]);
			else S[N] = aux[(2*N)-1];
			
			//ultimo caso nao da pra gerar no for
			S[(N-1)] = (extract[(2*N)-2:(2*N)-3] == 2'b00) ? 1'b0 : 1'b1;
		end
	
	generate
		 for(i = 0; i < N-1; i = i + 1)
			  begin : COUPLING
					assign extract[((2*i)+1):(2*i)] = aux[((2*i)+2):((2*i)+1)];
			  end
	endgenerate


	
	generate
		for(i = 0; i < N-2; i = i + 1)
			begin : ASSIGNING				
				always@(*)
					begin
						if(i >= 1'b1)
							begin
								case({extract[((2*i)+1)], extract[(2*i)]})
									2'b00: 
										begin
											case(i)
												3'b010:	//começa em 2 pq é o minimo pra um par 1011
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end
												3'b011:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end
												3'b100:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end												
												3'b101:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end												
												3'b110:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12]} == 12'b101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end												
												3'b111:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12], extract[(2*i)-13], extract[(2*i)-14]} == 14'b10101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12]} == 12'b101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b1;
																else S[i+1] = 1'b0;
															end
													end	
												default:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b1;
														else S[i+1] = 1'b0;
													end											
											endcase
										end
									2'b01:
										begin
											if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = ~(extract[((2*i)+1)] ^ extract[(2*i)]);
											else S[i+1] = extract[((2*i)+1)] ^ extract[(2*i)];
										end
									2'b10:
										begin
											case(i)
												3'b010:	//começa em 2 pq é o minimo pra um par 1011
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
																	else S[i+1] = 1'b1;
															end
													end
												3'b011:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
																	else S[i+1] = 1'b1;
															end
													end
												3'b100:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
																	else S[i+1] = 1'b1;
															end
													end												
												3'b101:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
																	else S[i+1] = 1'b1;
															end
													end												
												3'b110:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12]} == 12'b101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
																	else S[i+1] = 1'b1;
															end
													end												
												3'b111:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else
															begin
																if(({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12], extract[(2*i)-13], extract[(2*i)-14]} == 14'b10101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10], extract[(2*i)-11], extract[(2*i)-12]} == 12'b101010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8], extract[(2*i)-9], extract[(2*i)-10]} == 10'b1010101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6], extract[(2*i)-7], extract[(2*i)-8]} == 8'b10101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4], extract[(2*i)-5], extract[(2*i)-6]} == 6'b101011) ||
																	({extract[((2*i)-1)], extract[(2*i)-2], extract[(2*i)-3], extract[(2*i)-4]} == 4'b1011)) S[i+1] = 1'b0;
															else S[i+1] = 1'b1;
															end
													end
												default:
													begin
														if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
														else S[i+1] = 1'b1;
													end
											endcase
										end
									2'b11:
										begin
											if({extract[((2*i)-1)], extract[(2*i)-2]} == 2'b11) S[i+1] = 1'b0;
											else S[i+1] = 1'b0;
										end
								endcase
							end else 
									begin
										S[i+1] = extract[((2*i)+1)] ^ extract[(2*i)];
									end
					end
				
			end
	endgenerate
	
	
	generate
		for(i = 0; i < N; i = i + 1)
			begin : NEW_SUM_GEN
			
				RootAdder NewSum_inst_00 ( .A(A[i]),  .B(B[i]),  .S(aux[(2*i)+1:(2*i)]));
				
			end
	endgenerate 

endmodule 