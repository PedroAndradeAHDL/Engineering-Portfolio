module control
(
	input [31:0] instruction,
	input rst,
	input clk,
	input branchOn_CTRL,
	input zero,
	
	output reg erro,
	output reg [4:0] A_read,
	output reg [4:0] B_read,
	output reg [4:0] wr_address,
	output reg ctrl_wr,
	output reg [1:0]ALU_Op,
	output reg ALU_preMux,
	output reg ALU_posMux,
	output reg wr_mem,
	//output reg CS_WB,	//é um sinal de controle do decod de endereço do estagio anterior;
	output reg ALU_x_mem,
	output reg multiplier_St,
	
	output reg A_operand_hazard,
	output reg B_operand_hazard,
	output reg branchOn,
	output reg jmpFlag,
	output wire [25:0]jmpAddress
	//output reg [4:0] prev_reg,
	//output wire [4:0] prev_reg_old
);

	/*initial
		begin
			(* keep = 1 *) $init_signal_spy ("B_read", B_read, "auto");
			(* keep = 1 *) $init_signal_spy ("A_read", A_read, "auto");
		end*/

	// wire de reconhecimento de tipo de instrução
	wire [5:0] instType;
	wire [4:0] rs;
	wire [4:0] rt;
	//wire [15:0] offset;
	wire [4:0] rd;
	wire [5:0] R_Type_Inst_Identifier;
	
	//registro armazena o registro de escrita da instrução anterior
	//se o registro de leitura da isntrução atual for o mesmo de escrita da instrução anterior
	//o modulo emite sinais de controle para contornar o data hazard
	//O CAS DE LW NAO É TRATADO, SOMENTE OS DO REGISTER FILE!!!
	reg [4:0] prev_reg;
	wire [4:0] prev_reg_old;
	
	assign instType = instruction [31:26];
	assign rs = instruction [25:21];
	assign rt = instruction [20:16];
	assign rd = instruction [15:11];
	assign R_Type_Inst_Identifier = instruction [5:0];
	assign jmpAddress = instruction[25:0];
	
	always@(*)
		begin
			erro <= 0;
			A_read <= 0;	//A recebe o endereço
			B_read <= 0;	//B recebe o valor a ser guardado na memoria 
			ctrl_wr <= 0;	//escrita no register file (escita do dado lido)
			wr_mem <= 0;	//le da memoria
			ALU_Op <= 0;	//soma na ALU pra calculo de enderçeo efetivo 
			ALU_preMux <= 0;	//entrada B da ALU seleciona offset imediato
			ALU_posMux <= 0;	//escolhe a saida da ALU e nao do multiplicador
			ALU_x_mem <= 0;	//escolhe entre a saida da ALU ou da memoria de dados (aqui escolhe a memoria)
			wr_address <= 0;	//endereço de escrita no register file dado pelo registrador rt da instrução
			multiplier_St <= 0; //flag de start do multiplicador
			branchOn <= 0;
			jmpFlag <= 0;
			
			prev_reg <= 0;
			
			if(branchOn_CTRL & ~zero) branchOn <= 1;
			else if((instType >= 33) & (instType <= 37))
				begin
					//identificando instrução e definindo sinais de controle
					case(instType)
						//LW - load word 
						33:
							begin
								A_read <= rs;	//A recebe o endereço
								//B_read <= rs;	//B recebe o valor a ser guardado na memoria 
								ctrl_wr <= 1;	//escrita no register file (escita do dado lido)
								wr_mem <= 0;	//le da memoria
								ALU_Op <= 0;	//soma na ALU pra calculo de enderçeo efetivo 
								ALU_preMux <= 1;	//entrada B da ALU seleciona offset imediato
								ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
								ALU_x_mem <= 1;	//escolhe entre a saida da ALU ou da memoria de dados (aqui escolhe a memoria)
								wr_address <= rt;	//endereço de escrita no register file dado pelo registrador rt da instrução
								multiplier_St <= 0; //flag de start do multiplicador
							end
						//SW - store word 
						34:
							begin
								A_read <= rs;	//A recebe o endereço
								B_read <= rt;	//B recebe o valor a ser guardado na memoria 
								ctrl_wr <= 0;	//leitura do register file 
								wr_mem <= 1;	//escreve na memoria
								ALU_Op <= 0;	//soma na ALU pra calculo de enderçeo efetivo 
								ALU_preMux <= 1;	//entrada B da ALU seleciona offset imediato
								ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
								ALU_x_mem <= 1;	//escolhe entre a saida da mem 
								//wr_address <= rt;	//instruçãode comparação, nao grava o resultado
								multiplier_St <= 0; //flag de start do multiplicador
							end
						//BNE - branch on not equal
						35:
							begin
								A_read <= rs;	//A recebe o endereço
								B_read <= rt;	//B recebe o valor a ser guardado na memoria 
								ctrl_wr <= 0;	//leitura do register file 
								wr_mem <= 0;	//nao escreve na memoria
								ALU_Op <= 1;	//soma na ALU pra calculo de enderçeo efetivo 
								ALU_preMux <= 0;	//entrada B da ALU seleciona offset imediato
								ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
								ALU_x_mem <= 0;	//escolhe entre a saida da mem 
								//wr_address <= rt;	//endereço de escrita no register file dado pelo registrador rt da instrução
								multiplier_St <= 0; //flag de start do multiplicador
								branchOn <= 1;	//habilita o branch on PC
							end
						//ADDI - add immediate
						36:
							begin
								A_read <= rs;	//A recebe o operando 1
								//B_read <= rs;	//B recebe o valor a ser guardado na memoria 
								ctrl_wr <= 1;	//escrita do register file 
								//wr_mem <= 1;	//escreve na memoria
								ALU_Op <= 0;	//soma na ALU 
								ALU_preMux <= 1;	//entrada B da ALU seleciona offset imediato
								ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
								ALU_x_mem <= 0;	//escolhe a saida da ALU
								wr_address <= rt;	//endereço de escrita no register file dado pelo registrador rt da instrução
								multiplier_St <= 0; //flag de start do multiplicador
								
								//prev_reg <= rt;
							end
						//ORI - or immediate
						37:
							begin
								A_read <= rs;	//A recebe o operando 1
								//B_read <= rs;	//B recebe o valor a ser guardado na memoria 
								ctrl_wr <= 1;	//escrita do register file 
								//wr_mem <= 1;	//escreve na memoria
								ALU_Op <= 3;	//OR na ALU 
								ALU_preMux <= 1;	//entrada B da ALU seleciona offset imediato
								ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
								ALU_x_mem <= 0;	//escolhe a saida da ALU
								wr_address <= rt;	//endereço de escrita no register file dado pelo registrador rt da instrução
								multiplier_St <= 0; //flag de start do multiplicador
							end
						
						//indica erro de fora de faixa 
						default: erro <= 1;
					endcase
				end else if(instType == 11)	//R type instructions 
								begin
									case(R_Type_Inst_Identifier)
										//ADD
										32:
											begin
												A_read <= rs;	//A recebe o operando 1
												B_read <= rt;	//B recebe o operando 2
												ctrl_wr <= 1;	//escrita do register file 
												//wr_mem <= 1;	//escreve na memoria
												ALU_Op <= 0;	//soma na ALU 
												ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
												ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
												ALU_x_mem <= 0;	//escolhe a saida da ALU
												wr_address <= rd;	//endereço de escrita no register file dado pelo registrador rd da instrução
												multiplier_St <= 0; //flag de start do multiplicador
											end
										//SUB
										34:
											begin
												A_read <= rs;	//A recebe o operando 1
												B_read <= rt;	//B recebe o operando 2
												ctrl_wr <= 1;	//escrita do register file 
												//wr_mem <= 1;	//escreve na memoria
												ALU_Op <= 1;	//subtração na ALU 
												ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
												ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
												ALU_x_mem <= 0;	//escolhe a saida da ALU
												wr_address <= rd;	//endereço de escrita no register file dado pelo registrador rd da instrução
												multiplier_St <= 0; //flag de start do multiplicador
											end
										//AND
										36:
											begin
												A_read <= rs;	//A recebe o operando 1
												B_read <= rt;	//B recebe o operando 2
												ctrl_wr <= 1;	//escrita do register file 
												//wr_mem <= 1;	//escreve na memoria
												ALU_Op <= 2;	//AND na ALU 
												ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
												ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
												ALU_x_mem <= 0;	//escolhe a saida da ALU
												wr_address <= rd;	//endereço de escrita no register file dado pelo registrador rd da instrução
												multiplier_St <= 0; //flag de start do multiplicador
											end
										//OR
										37:
											begin
												A_read <= rs;	//A recebe o operando 1
												B_read <= rt;	//B recebe o operando 2
												ctrl_wr <= 1;	//escrita do register file 
												//wr_mem <= 1;	//escreve na memoria
												ALU_Op <= 3;	//OR na ALU 
												ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
												ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
												ALU_x_mem <= 0;	//escolhe a saida da ALU
												wr_address <= rd;	//endereço de escrita no register file dado pelo registrador rd da instrução
												multiplier_St <= 0; //flag de start do multiplicador
											end
										//MUL
										50:
											begin
												A_read <= rs;	//A recebe o operando 1
												B_read <= rt;	//B recebe o operando 2
												ctrl_wr <= 1;	//escrita do register file 
												//wr_mem <= 1;	//escreve na memoria
												//ALU_Op <= 0;	//soma na ALU 
												//ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
												ALU_posMux <= 0;	//escolhe a saida do multiplicador e nao da ALU
												ALU_x_mem <= 0;	//escolhe a saida da "ALU"
												wr_address <= rd;	//endereço de escrita no register file dado pelo registrador rd da instrução (NAO SUPORTA O PIOR CASO!!!)
												multiplier_St <= 1; //flag de start do multiplicador
											end
										
										//indica erro de fora de faixa 
										default: erro <= 1;
									endcase 
								end else if(instType == 2)	//B type instruction
												begin
													jmpFlag <= 1;
												end else if(instType == 0)		//instrução nop
																begin
																	A_read <= 0;	//A recebe r0
																	B_read <= 0;	//B recebe r0
																	ctrl_wr <= 0;	//escrita do register file 
																	wr_mem <= 0;	//nao escreve na memoria
																	ALU_Op <= 0;	//soma na ALU (tanto faz a operação)
																	ALU_preMux <= 0;	//entrada B da ALU seleciona operando 2
																	ALU_posMux <= 1;	//escolhe a saida da ALU e nao do multiplicador
																	ALU_x_mem <= 0;	//escolhe a saida da ALU
																	wr_address <= 0;	//endereço de escrita no register file = r0 (nao escreve nada pois é harwired=0)
																	multiplier_St <= 0; //flag de start do multiplicador
																end
																
																prev_reg <= wr_address;
		end
		
	always@(*)
		begin
			//se o registro de leitura for igual ao registro de escrita anterior, exceto 0
			if((A_read != 0) & (A_read == prev_reg_old)) A_operand_hazard <= 1;
			else A_operand_hazard <= 0;
			
			if((B_read != 0) & (B_read == prev_reg_old)) B_operand_hazard <= 1;
			else B_operand_hazard <= 0;
		end
		
	//instanciando o registro prev_reg
	register #(.WIDTH(5)) prev_reg_01
		(
			.Clk(clk),
			.rst(rst),
			.d(prev_reg),
			.q(prev_reg_old)
		);

endmodule 