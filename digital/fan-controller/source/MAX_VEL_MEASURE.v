module MAX_VEL_MEASURE(

	input FR,
	input RST,
	input [10:0]DIV,
	
	output reg LLC //sinal de 1s de frequencia

	);
	
	reg [6:0]CNT;

	
	always@(posedge FR or negedge RST)
		begin
			if(!RST)
				begin
					CNT = 7'b0;
					LLC = 1'b0;
				end
			else
				begin
					if(CNT != DIV)
						begin
							CNT = CNT + 1'b1;
						end
					else
						begin
							LLC = !LLC;
							CNT = 1'b0;
						end
				end
		end
	
endmodule 