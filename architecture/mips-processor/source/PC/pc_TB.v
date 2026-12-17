`timescale 1ns/100ps
module pc_TB();

	reg clk;
	reg rst;
	
	wire [31:0] pc_out;
	
	pc DUT
	(
		.clk(clk),
		.rst(rst),
		.pc_out(pc_out)
	);
	
	always #5 clk = ~clk;
	
	initial 
		begin
			clk = 0;
			rst = 1;
			
			#5;
			
			rst = 0;
			
			#5;
			
			rst = 1;
			
			#10000;
			$stop;
		end

endmodule 