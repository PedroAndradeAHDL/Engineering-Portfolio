module Counter (
	input Load, Clk,
	output reg K,
	output reg [6:0]cnt
);

	//declarando o registro de contador
	//reg [5:0]cnt;
	
	always@(posedge Clk or posedge Load)
		begin
			if(Load)
				begin
					K <= 0;
					cnt <= 0;
				end else
						begin
							cnt <= cnt + 1;
							
							if(cnt == 34) K <= 1;
								else K <= 0;

						end
		end

endmodule
