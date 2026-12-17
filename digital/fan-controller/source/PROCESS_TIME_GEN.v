module PROCESS_TIME_GEN(

	input LLC2,
	input RST,
	input [4:0]CORE_INT,
	
	output reg PROCESS_SIGNAL


	);
	
	
	reg [4:0]AUX_CNT;



	//geraçao de tempo de processamento em segundos
	always@(posedge LLC2 or negedge RST)
		begin
			if(!RST)
				begin
					AUX_CNT = 5'b0;
					PROCESS_SIGNAL = 1'b0;
				end
				
			else
				begin	
					if(AUX_CNT != CORE_INT)
						begin
							AUX_CNT = AUX_CNT + 1'b1;
							
							if(AUX_CNT == CORE_INT)
								begin
									PROCESS_SIGNAL = !PROCESS_SIGNAL;
									AUX_CNT = 1'b0;
								end
							else
								begin
									AUX_CNT = AUX_CNT;
								end
						end
					else
						begin
							AUX_CNT = AUX_CNT;
						end
				end
		end
	
endmodule 