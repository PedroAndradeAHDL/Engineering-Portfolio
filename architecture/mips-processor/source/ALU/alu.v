module alu
(
	input [31:0] operand_A,
	input [31:0] operand_B,
	input [1:0] Op,
	
	//a saida nao representa o pior caso de uma soma de numros de 32 bits
	output reg [31:0] Result,
	output reg zero
);

	//a ALU é uma unidade asincrona, ou seja, realzia as operações sem clock
	//definição das operações:
	//00 = soma
	//01 = subtração
	//10 = and
	//11 = or
	
	always@(*)
		begin
			case(Op)
				2'b00: Result = operand_A + operand_B;
				2'b01: Result = operand_A - operand_B;
				2'b10: Result = operand_A & operand_B;
				2'b11: Result = operand_A | operand_B;
				endcase 
			
			if(Result == 0) zero = 1;
			else zero = 0;
		end

endmodule 