module DIV_GEN(

	input [4:0]CORE_FREQ,
	input RST,
	input [10:0]A,
	
	output reg [10:0]DIV,
	output reg [10:0]DIV_AUX,
	output reg [10:0]DIV_AUX2
	
	);
	
	always@(*)
			begin
				if(!RST)
					begin
						DIV = 11'b0;
						DIV_AUX = 11'b0;
					end
				else
					begin
						DIV_AUX2 = ((A/4)*CORE_FREQ);
						DIV = ((A/2)*CORE_FREQ);
						DIV_AUX = (A*CORE_FREQ);
					end
			end
	
endmodule 