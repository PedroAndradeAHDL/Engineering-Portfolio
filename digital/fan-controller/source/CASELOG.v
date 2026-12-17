module CASELOG(
	
	input CLK,
	input RST,
	input CALL,
	input [11:0]VLR,
	input [2:0]OPR,
	
	output reg [1:0]PRIORITY,
	output reg OPERAND,
	output reg [4:0]CORE_FREQ,
	output reg [11:0]TARGET,
	output reg [6:0]STEP,
	output reg [4:0]CORE_INT



	);



	//logica case  OPR
	always@(posedge CLK or negedge RST or posedge CALL)
		begin
		
			if(!RST)
				begin
					PRIORITY = 2'b0;
					OPERAND = 1'b0;
					CORE_FREQ = 5'b0;
					TARGET = 12'b0;
					STEP = 7'b0;
					CORE_INT = 5'b0;
				end
			else
				begin			
					if(CLK)
						begin
							case(OPR)
								3'b000: //define a operação
									begin
										if(VLR == 1'b1)
											begin
												OPERAND = 1'b1;
											end
										else
											begin
												OPERAND = 1'b0;
											end
											
										//reseta a prioridade
										//PRIORITY = 1'b0;
										
									end
								3'b001: //diz a frequencia do sinal de refencia
									begin
										CORE_FREQ = VLR[4:0];
									end
								3'b010: //define a velocidade alvo em RMP
									begin
										TARGET = VLR;
									end
								3'b011: //define o passo de mudança em PWM
									begin
										STEP = VLR[4:0];
									end
								3'b100: //define o intervalo de processamento em segundos, com maximo de 32s
									begin
										CORE_INT = VLR[4:0];
									end
								3'b101: //mensura a velocidade maxima em RPM
									begin
										PRIORITY = 2'b01;
										OPERAND = 1'b1;
									end
								3'b110: //seleciona a velocidade em VEL
									begin
										if(VLR == 1'b0)
											begin
												PRIORITY = 1'b0;
											end
										else
											begin
												PRIORITY = 2'b10;
												OPERAND = 1'b1;
											end
									end
								3'b111: //reservado: desativa o modulo
									begin
										OPERAND = 1'b0;
									end
							endcase
						end
				end
			if(CALL)
				begin
					PRIORITY = 1'b0;
				end
		end


endmodule 