module PWM_COUNTER(FR, RST, CNT);
	
	input FR;
	input RST;
	output reg [6:0]CNT;
	
	always@(posedge FR or negedge RST)
		begin
			if(!RST)
				begin
					CNT = 1'b0;
				end
			else
				begin					
					if(CNT != 100)
						begin
							CNT = CNT + 1;
						end
					else
						begin
							CNT = 1'b0;
						end
				end
		end
	
endmodule 