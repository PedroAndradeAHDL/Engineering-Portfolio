module ADDRDecoding_Prog
(
	input [31:0] Addr_in,
	input clk,
	
	output wire [9:0] Addr_out,
	output reg cs
);

	reg [31:0] aux;
	
	assign Addr_out = aux[9:0];

	always@(*)
		begin
			if((Addr_in >= 32'h350) && (Addr_in <= 32'h134f))
				begin	
					//ajustando a faixa de endereço
					aux <= Addr_in - 32'h350;
					cs <= 1;
				end else 
						begin
							cs <= 0;
							aux <= 0;
						end
		end

endmodule 