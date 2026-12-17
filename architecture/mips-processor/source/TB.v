`timescale 1ns/100ps
module TB();

	//reg CLK;
	reg CLK_MUL;
	reg CLK_SYS;
	reg rst;
	reg Prog_BUS_READ;
	
	wire [31:0] Data_BUS_WRITE;
	wire WE;
	wire CS;
	wire CS_P;
	wire [31:0] ADDR_Prog;
	wire [31:0] ADDR;
	
	wire [31:0] writeBack;
	wire iWE;
	wire [9:0] iAddress;
	wire CS_WB;
	
	reg [31:0] Instruction;
	reg [31:0] Register_File_A_out;
	reg [31:0] Register_File_B_out;
	reg [4:0] A_read;
	reg [4:0] B_read;
	reg [31:0] ALU_Operand_B;
	
	initial
		begin
			$init_signal_spy("/DUT/mux_InstMem_out", "/TB/Instruction", 1);
			$init_signal_spy("/DUT/Register_File_A_out", "/TB/Register_File_A_out", 1);
			$init_signal_spy("/DUT/Register_File_B_out", "/TB/Register_File_B_out", 1);
			$init_signal_spy("/DUT/A_read", "/TB/A_read", 1);
			$init_signal_spy("/DUT/B_read", "/TB/B_read", 1);
			$init_signal_spy("/DUT/ALU_Operand_B", "/TB/ALU_Operand_B", 1);
		end
	
	cpu DUT
		(
			//.CLK(CLK),
			.CLK_SYS(CLK_SYS),
			.CLK_MUL(CLK_MUL),
			.rst(rst),
			.Prog_BUS_READ(Prog_BUS_READ),
			
			.Data_BUS_WRITE(Data_BUS_WRITE),
			.writeBack(writeBack),
			.iWE(iWE),
			.iAddress(iAddress),
			.CS_WB(CS_WB),
			.WE(WE),
			.CS(CS),
			.CS_P(CS_P),
			.ADDR_Prog(ADDR_Prog),
			.ADDR(ADDR)
		);
		
		//freq de 400MHz, tal como configurado na PLL
		//always #1.25 CLK = ~CLK;
		
		//10MHz
		always #50 CLK_SYS = ~CLK_SYS;
		
		//400MHz
		always #1.25 CLK_MUL = ~CLK_MUL;
		
		initial	
			begin
				//CLK = 0;
				CLK_MUL = 0;
				CLK_SYS = 0;
				
				rst = 1;
				#2;
				rst = 0;
				#2;
				rst = 1;
				
				#200000;
				$stop;
			end
			
		/*initial
			begin
				$monitor("Time %0d, zero: %b", $time, DUT.zero);
			end*/

endmodule 