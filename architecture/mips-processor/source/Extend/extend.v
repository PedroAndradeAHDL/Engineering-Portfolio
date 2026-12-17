module extend
(
	input [15:0] offset_In,
	output reg [31:0] offset_Out
);

	wire MSB;
	
	assign MSB = offset_In[15];
	
	always@(*)
		begin
			if(MSB) offset_Out = 32'hffff0000 | offset_In;
			else offset_Out = 32'h0000ffff & offset_In;
		end

endmodule 