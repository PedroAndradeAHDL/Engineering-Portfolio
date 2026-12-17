module FR_KHZ_INST(

	input FR,
	input RST,
	input [10:0]DIV,
	input [10:0]DIV_AUX2,
	
	
	output reg LLC,
	output reg LLC2

	);
	
	reg [11:0]CNT;
	reg [11:0]CNT2;

	
	always@(posedge FR or negedge RST)
		begin
			if(!RST)
				begin
					LLC = 1'b0;
					CNT = 7'b0;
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
							CNT = 1'b1;
						end
				end
		end
		
		
		
		
		
	always@(posedge FR or negedge RST)
		begin
			if(!RST)
				begin
					LLC2 = 1'b0;
					CNT2 = 7'b0;
				end
			else
				begin	
					if(CNT2 != DIV_AUX2)
						begin
							CNT2 = CNT2 + 1'b1;
						end
					else
						begin
							LLC2 = !LLC2;
							CNT2 = 1'b1;
						end
				end
		end
		

	
endmodule 