module PWM_MANAGEM(

	input OPERAND,
	input [11:0]NUM_REV_S,
	input FR,
	input RST,
	input [1:0]PRIORITY,
	input [6:0]CNT_PWM,
	input [6:0]PWM_NOW,
	input PIN,
	
	output reg PWM,
	output reg [11:0]MAX_VEL,
	output reg CTR,
	output reg STARTSTOP,
	output reg CALL

);

	//modulador PWM com ordem de prioridade
	always@(posedge FR or negedge RST)
		begin
			
			if(!RST)
				begin
					PWM = 1'b0;
					MAX_VEL = 11'b0;
					CTR = 1'b0;
					STARTSTOP = 1'b0;
					CALL = 1'b0;
				end
			else
				begin
					case(PRIORITY)
						2'b00: //define a velocidade como a corrente
							begin
								if(CNT_PWM < PWM_NOW)
									begin
										PWM = 1'b1;
									end
								else
									begin
										PWM = 1'b0;
									end
							end
						2'b01: //mensura a velocidade maxima em rpm
							begin
								PWM = 1'b1;
								//inicia o contador
								STARTSTOP = 1'b1;
								
								if(PIN)
									begin
										MAX_VEL = (NUM_REV_S * 60);
										STARTSTOP = 1'b0;
										CALL = 1'b1;
									end
							end 
						2'b10: //define a velocidade como maxima
							begin
								PWM = 1'b1;
							end
						2'b11: //reservado: mantem a velocidade corrente
							begin
								if(CNT_PWM < PWM_NOW)
									begin
										PWM = 1'b1;
									end
								else
									begin
										PWM = 1'b0;
									end
							end
					endcase
					
					//atribuindo CTR
					if(OPERAND)
						begin
							CTR = PWM;
						end
					if(!OPERAND)
						begin
							CTR = 1'b0;
						end
				end
			
		end

endmodule 