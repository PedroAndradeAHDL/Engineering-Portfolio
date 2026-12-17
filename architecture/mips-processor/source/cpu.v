/*	AVALIAÇÃO

a) A latencia do sistema é de 100ns;
b) O throughput do sistema é de uma instrução por ciclo de clock;
c) A máxima frequência operacional entregue pelo Time Quest Timing Analizer foi de 136.26MHz;
FPGA utilizada: Cyclone IV GX: EP4CGX150DF31I7AD fast 1200mv -40C Model
d) A máxima frequência de operação do sistema é ,também, de 136.26MHz;
e) Não haverá problemas com meta estabilidade pois estamos utilizando uma PLL e clocks que são multiplos (10MHz e 400MHz);
f) Não é necessariamente eficiente em termos de velocidade pois limita o clock maximo do sistemaem, pelo menos, 34 vezes menos que o clock do multiplicador (arquitetura de 32 bits);
g) Uma possível modificação que poderia ser feita no sistema é aumentar os estágios, diminuindo assim o caminho critico e possibilitando o aumento do clock do sistema;

	NOTA: O SISTEMA TRATA O CASO DE DATA HAZARD VIA HARDWARE!
	NOTA: NÃO CONSEGUIMOS UTILIAR O $init_signal_spy, PORTANTO FIZEMOS OS SINAIS DE MONITORAMENTO OUTPUTS WIRES!
	NOTA: A INICIALIZAÇÃO DA MEMORIA COM ARQUIVOS DE INICIALIZAÇÃO FERRAVA O PROCESSAMENTO, PROVAVELMENTE POR DITA COMO OS ENDERÇOS SÃO ORGANIZADOS, 
			TENTAMOS DE TUDO, MAS NO FINAL PREFERIMOS UTILIZAR UM CODIGO DE PROGRAMA QUE, ANTES DE EXECUTAR O PROGRAMA DE AVALIAÇÃO
			INICIALIZAVA AS PRIMEIRAS POSIÇÕE DA MEMORIA COM OS VALORES REQUERIDOS NO PDF DO PROJETO! O ARQUIVO DATA.HEX ATÉ EXISTE
			NA PASTA DO PROJETO, MAS NAO O UTILIZAMOS!!! 
	NOTA: POR ALGUM MOTIVO DEPOIS DE ADICIONAR A PLL NO PROJETO A SIMULAÇÃO DEMORA QUASE 8 MINUTOS, POR ISSO OS SINAIS DE CLOCK DIRETO
			PERMANECEM COMENTADOS
			
GRUPO
	ISABELLE FRANCINE GUEDES ROMAO
	FELIPE KENZO ARAKI
	PEDRO ANDRADE GOMES

*/








module cpu
(
	//input CLK,
	input CLK_MUL,
	input CLK_SYS,
	input rst,
	input [31:0] Prog_BUS_READ,
	input [31:0] Data_BUS_READ,
	
	//sinais externos para monitoramwento
	output wire [31:0] Data_BUS_WRITE,
	output wire WE,
	output wire CS,
	output wire CS_P,
	output wire [31:0] ADDR_Prog,
	output wire [31:0] ADDR,
	
	//sinais internos para monitoramwento
	output wire [31:0] writeBack,
	output wire iWE,
	output wire [9:0] iAddress,
	output wire CS_WB
);

	/*initial 
		begin
			$init_signal_spy("/cpu/zero", "/cc/zero", 1, 1);
		end*/

		

	//PLL wires declare
	//wire CLK_MUL;
	//wire CLK_SYS;

	//PC wire declare
	(*keep=1*) wire zero;
	(*keep=1*) wire branchOn_CTRL;
	(*keep=1*) wire [31:0] IMM_out;
	(*keep=1*) wire jmpFlag;
	(*keep=1*) wire [25:0]jmpAddress;
	
	//ADDRDecoding_Prog wires declare
	(*keep=1*) wire [9:0] Addr_out;
	
	//instruction fetch mux wires declare
	(*keep=1*) wire [31:0] mux_InstMem_out;
	
	//InstMem wires declare
	(*keep=1*) wire [31:0] InstMem_out;
	
	//extend wires declare
	(*keep=1*) wire [31:0] extend_out;
	(*keep=1*) wire [15:0] offset_In;
	
	//A register wires declare
	(*keep=1*) wire [31:0] RF_A_out;
	(*keep=1*) wire [31:0] A_out;
	
	//B register wires declare
	(*keep=1*) wire [31:0] RF_B_out;
	
	//CTRL_ID register wires declare
	(*keep=1*) wire [13:0] CTRL_ID_out;
	
	//register file wires declare
	(*keep=1*) wire Register_File_WR_Enable_WB;
	(*keep=1*) wire [4:0] wr_address_WB;
	(*keep=1*) wire [4:0] A_read;
	(*keep=1*) wire [4:0] B_read;
	(*keep=1*) wire [31:0] Register_File_A_out;
	(*keep=1*) wire [31:0] Register_File_B_out;
	//wire [31:0] writeBack;
	
	//control wires declare
	(*keep=1*) wire [4:0] wr_address;
	(*keep=1*) wire Register_File_WR_Enable;
	(*keep=1*) wire [1:0] ALU_Op;
	(*keep=1*) wire ALU_preMux;
	(*keep=1*) wire ALU_posMux;
	(*keep=1*) wire wr_mem;
	(*keep=1*) wire ALU_x_mem;
	(*keep=1*) wire multiplier_St;
	(*keep=1*) wire A_operand_hazard;
	(*keep=1*) wire B_operand_hazard;
	(*keep=1*) wire branchOn;
	
	//ALU pre mux wires declare
	(*keep=1*) wire ALU_preMux_CTRL;
	(*keep=1*) wire [31:0] ALU_Operand_B;
	
	//ALU pos mux declare
	(*keep=1*) wire ALU_posMux_CTRL;
	
	//multiplicador wires declare
	(*keep=1*) wire multiplier_St_CTRL;
	(*keep=1*) wire [15:0] Multiplicando;
	(*keep=1*) wire [15:0] Multiplicador;
	(*keep=1*) wire [31:0] multiplicador_out;
	
	//ALU wires declare
	(*keep=1*) wire [1:0] ALU_Op_CTRL;
	(*keep=1*) wire [31:0] ALU_out;
	
	//datamemory wires declare
	(*keep=1*) wire [31:0] datamemory_out;
	
	//CTRL_MEM register wires declare
	(*keep=1*) wire [7:0] CTRL_MEM_out;
	
	//D register wires declare
	(*keep=1*) wire [31:0] D_out;
	
	//internal_x_external_mem_mux wires declare
	(*keep=1*) wire [31:0] internal_x_external_mem_mux_out;
	
	//ALU_x_mem_mux wires declare
	(*keep=1*) wire ALU_x_mem_WB;
	
	//middle wires (usages as register entraces)
	(*keep=1*) wire ALU_x_mem_CTRL;
	(*keep=1*) wire Register_File_WR_Enable_CTRL;
	(*keep=1*) wire [4:0] wr_address_CTRL;	
	
	//bits de entrada do extend
	(*keep=1*) assign offset_In = mux_InstMem_out[15:0];
	
	//separando os sinais de controle do ID
	assign ALU_x_mem_CTRL = CTRL_ID_out[0];
	assign WE = CTRL_ID_out[1];
	assign ALU_posMux_CTRL = CTRL_ID_out[2];
	assign ALU_preMux_CTRL = CTRL_ID_out[3];
	assign ALU_Op_CTRL = CTRL_ID_out[5:4];
	assign Register_File_WR_Enable_CTRL = CTRL_ID_out[6];
	assign wr_address_CTRL = CTRL_ID_out[11:7];
	assign multiplier_St_CTRL = CTRL_ID_out[12];
	assign branchOn_CTRL = CTRL_ID_out[13];
	
	assign Multiplicando = A_out[15:0];
	assign Multiplicador = Data_BUS_WRITE[15:0];
	
	//separando os sianis de controle do WB
	assign wr_address_WB = CTRL_MEM_out[7:3];
	assign Register_File_WR_Enable_WB = CTRL_MEM_out[2];
	assign ALU_x_mem_WB = CTRL_MEM_out[1];
	assign CS_WB = CTRL_MEM_out[0];

	
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________INSTRUCION FETCH_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

	//instanciando a PLL
	/*PLL PLL_01
		(
			.inclk0(CLK),
			.c0(CLK_SYS),
			.c1(CLK_MUL)
		);*/
	
	//instanciando pc
	pc pc_01
		(
			.clk(CLK_SYS),
			.rst(rst),
			.pc_out(ADDR_Prog),
			.zero(zero),
			.branchOn(branchOn_CTRL),
			.branchOffset(IMM_out),
			.jmpFlag(jmpFlag),
			.jmpAddress(jmpAddress)
		);
		
	//instanciando ADDRDecoding_Prog
	ADDRDecoding_Prog ADDRDecoding_Prog_01
		(
			.Addr_in(ADDR_Prog),
			.clk(CLK_SYS),
			.Addr_out(Addr_out),
			.cs(CS_P)
		);
		
	//instanciando o mux do instruction fetch
	mux #(.N(2), .WIDTH(32)) mux_IF
		(
			.in({InstMem_out, Prog_BUS_READ}),
			.sel(CS_P),
			.out(mux_InstMem_out)
		);
		
	//instanciando InstMem
	InstMem InstMem_01
		(
			.clock(CLK_SYS),
			.address(Addr_out),
			.q(InstMem_out)
		);
		
		
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________INSTRUCTION DECOD_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

	//instanciando extend
	extend extend_01
		(
			.offset_In(offset_In),
			.offset_Out(extend_out)
		);
		
	//instanciando o registro IMM
	register #(.WIDTH(32)) IMM
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d(extend_out),
			.q(IMM_out)
		);
		
	//instanciando o registro A
	register #(.WIDTH(32)) A
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d(RF_A_out),
			.q(A_out)
		);
		
	//instanciando o registro B
	register #(.WIDTH(32)) B
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d(RF_B_out),
			.q(Data_BUS_WRITE)
		);
		
	//instanciando o registro CTRL_ID
	register #(.WIDTH(14)) CTRL_ID
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d({branchOn, multiplier_St, wr_address, Register_File_WR_Enable, ALU_Op, ALU_preMux, ALU_posMux, wr_mem, ALU_x_mem}),
			.q(CTRL_ID_out)
		);
		
	//instanciando registerfile
	registerfile registerfile_01
	(
		.clk(CLK_SYS),
		.rst(rst),
		.wr(Register_File_WR_Enable_WB),
		.dataIn(writeBack),
		.wrAddress(wr_address_WB),
		.rdAddress1(A_read),
		.rdAddress2(B_read),
		.dataOut1(Register_File_A_out),
		.dataOut2(Register_File_B_out)
	);
	
	//instanciando control
	control controlcontrol_01
		(
			.instruction(mux_InstMem_out),
			.rst(rst),	//necessita do rst para o registrador interno que trata os sinais de controle do data hazard
			.clk(CLK_SYS), 	//necessita do clock para o registrador interno que trata os sinais de controle do data hazard
			.A_read(A_read),
			.B_read(B_read),
			.wr_address(wr_address),
			.ctrl_wr(Register_File_WR_Enable),
			.ALU_Op(ALU_Op),
			.ALU_preMux(ALU_preMux),
			.ALU_posMux(ALU_posMux),
			.wr_mem(wr_mem),
			.ALU_x_mem(ALU_x_mem),
			.multiplier_St(multiplier_St),
			.A_operand_hazard(A_operand_hazard),
			.B_operand_hazard(B_operand_hazard),
			.branchOn(branchOn),
			.jmpFlag(jmpFlag),
			.jmpAddress(jmpAddress),
			.branchOn_CTRL(branchOn_CTRL),
			.zero(zero)
		);
		
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________EXECUTE_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

	//instanciando o ALU_preMux
	mux #(.N(2), .WIDTH(32)) ALU_preMux_01
		(
			.in({IMM_out, Data_BUS_WRITE}),
			.sel(ALU_preMux_CTRL),
			.out(ALU_Operand_B)
		);
		
	//instanciando o ALU_posMux
	mux #(.N(2), .WIDTH(32)) ALU_posMux_01
		(
			.in({ALU_out, multiplicador_out}),
			.sel(ALU_posMux_CTRL),
			.out(ADDR)
		);
		
	//instanciando o multiplcador
	multiplicador multiplicador_01
		(
			.Clk(CLK_MUL),
			.rst(rst),
			.St(multiplier_St_CTRL),
			.Multiplicando(Multiplicando),
			.Multiplicador(Multiplicador),
			.Produto(multiplicador_out)
		);
		
	//instanciando a ALU
	alu alu_01
		(
			.operand_A(A_out),
			.operand_B(ALU_Operand_B),
			.Op(ALU_Op_CTRL),
			.Result(ALU_out),
			.zero(zero)
		);
		
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________MEMORY_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

	//instanciando ADDRDecoding
	ADDRDecoding ADDRDecoding_01
		(
			.Addr_in(ADDR),
			.WE(WE),
			.Addr_out(iAddress),
			.iWE(iWE),
			.cs(CS)
		);
		
	//instanciando datamemory
	datamemory datamemory_01
		(
			.address(iAddress),
			.clock(CLK_SYS),
			.data(Data_BUS_WRITE),	//POSSIVEL PROBLEMA NAS INSTRUÇÕE DE LOAD/STORE!!!!!!!!!!!!!!!
			.wren(iWE),
			.q(datamemory_out)
		);
		
	//instanciando o registro CTRL_MEM
	register #(.WIDTH(8)) CTRL_MEM
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d({wr_address_CTRL, Register_File_WR_Enable_CTRL, ALU_x_mem_CTRL, CS}),
			.q(CTRL_MEM_out)
		);
		
	//instanciando o registro D
	register #(.WIDTH(32)) D
		(
			.Clk(CLK_SYS),
			.rst(rst),
			.d(ADDR),
			.q(D_out)
		);
		
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________WRITE BACK_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

	//instanciando o internal_x_external_mem_mux
	mux #(.N(2), .WIDTH(32)) internal_x_external_mem_mux
		(
			.in({Data_BUS_READ, datamemory_out}),
			.sel(CS_WB),
			.out(internal_x_external_mem_mux_out)
		);
		
	//instanciando o ALU_x_mem_mux
	mux #(.N(2), .WIDTH(32)) ALU_x_mem_mux
		(
			.in({internal_x_external_mem_mux_out, D_out}),
			.sel(ALU_x_mem_WB),
			.out(writeBack)
		);
		
/////////////////////////////////////////////////////////////////////////////////////////
////////////////////////______________DATA HAZARD TREATMENT_______________________////////////
/////////////////////////////////////////////////////////////////////////////////////////

//os data hazard sao tratados apenas para os registros do register file, mas nao para as instruções LW e SW

	//instanciando mux RF_A (intermedio do register file e o registrador A)
	mux #(.N(2), .WIDTH(32)) RF_A
		(
			.in({ADDR, Register_File_A_out}),
			.sel(A_operand_hazard),
			.out(RF_A_out)
		);
		
	//instanciando mux RF_B (intermedio do register file e o registrador A)
	mux #(.N(2), .WIDTH(32)) RF_B
		(
			.in({ADDR, Register_File_B_out}),
			.sel(B_operand_hazard),
			.out(RF_B_out)
		);
		
endmodule 