module ADDRDecoding
(
	input [31:0] Addr_in,
	input WE,
	//input clk,
	
	output wire [9:0] Addr_out,
	output reg iWE,
	output reg cs
);

	reg [31:0] aux;
	assign Addr_out = aux[9:0];

	always@(*)
		begin
			if((Addr_in >= 32'h250) && (Addr_in <= 32'h124f))
				begin	
					//ajustando a faixa de endereço
					aux <= Addr_in - 32'h250;
					cs <= 0;
					
					if(WE) iWE <= 1;
					else iWE <= 0;
				end else 
						begin
							cs <= 1;
							aux <= 0;
							iWE <= 0;
						end
		end

endmodule 