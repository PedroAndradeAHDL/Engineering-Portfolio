`timescale 1ns/100ps
module ADDRDecoding_Prog_TB();

	reg [31:0] Addr_in;
	reg clk;
	
	wire [9:0] Addr_out;
	wire cs;
	
	integer i;
	
	ADDRDecoding_Prog DUT
	(
		.Addr_in(Addr_in),
		.Addr_out(Addr_out),
		.clk(clk),
		.cs(cs)
	);
	
	always #4 clk = ~clk;
	
	initial
		begin
			clk = 0;
			
			for(i = 0; i < 5000; i = i + 4)
				begin
					#10;
					Addr_in = i;
				end
			#50;
			$stop;
		end
	
endmodule 