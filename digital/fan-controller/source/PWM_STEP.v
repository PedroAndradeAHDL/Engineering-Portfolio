module PWM_STEP(

	input PROCESS_SIGNAL,
	input RST, 
	input [6:0]STEP,
	input [11:0]VEL,
	input [11:0]TARGET,
	
	output reg [6:0]PWM_NOW


	);

		
		//logica de meta RPM por passo de atualizaçao
		always@(negedge PROCESS_SIGNAL or negedge RST)
			begin
				if(!RST)
					begin
						PWM_NOW = 7'b0;
					end
				else
					begin
						if(TARGET > VEL)
							begin
							
								if((100 - PWM_NOW) >= STEP)
									begin
										PWM_NOW = PWM_NOW + STEP;
									end
								else
									begin
										PWM_NOW = 100;
									end
							end
						else
							begin
								if(PWM_NOW >= STEP)
									begin
										PWM_NOW = PWM_NOW - STEP;
									end
								else
									begin
										PWM_NOW = 1'b1;
									end
							end
					end
			end 	

endmodule 