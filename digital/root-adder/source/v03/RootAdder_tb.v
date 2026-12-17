`timescale 1ns/1ps
module RootAdder_tb();

	reg A;
	reg B;
	
	wire [1:0] S;

	RootAdder DUT
		(
			.A(A),
			.B(B),
			.S(S)
		);
		
	integer i;
		
	initial
		begin
			for(i = 0; i < 4; i = i + 1)
				begin
					{A, B} = i;
					
					#5;
				end
				
			$stop;
			
		end

endmodule 