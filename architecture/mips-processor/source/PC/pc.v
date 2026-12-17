module pc
(
	input clk,
	input rst,
	input zero,	//zero flag
	input [31:0] branchOffset,
	input branchOn,
	input [25:0]jmpAddress,
	input jmpFlag,
	
	output reg [31:0] pc_out
);

	reg pc_st;

	always@(posedge clk or negedge rst)
		begin
			if(~rst) 
				begin
					pc_out <= 32'h350;
					pc_st <= 0;
				end else
						begin
							//garantindo que o endereço 0 seja estavel no primeiro ciclo de clock
							if(~pc_st)
								begin
									pc_out <= 32'h350;
									pc_st <= 1;
								end else
										begin
											//pc+4
											if(jmpFlag) pc_out<= {6'b0, jmpAddress} + 32'h350;
											else if(~branchOn) pc_out <= pc_out + 4;
													else if(~zero) pc_out <= pc_out + branchOffset - 4;
															else pc_out <= pc_out + 4;
										end
						end
		end

endmodule 