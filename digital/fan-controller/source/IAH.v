module IAH(

	//declarando entradas
	input [2:0]OPR,
	input [11:0]VLR,
	input CLK,
	input REV,
	input RST,
	input FR,
	
	//declarando saidas
	output wire CTR,
	output wire [11:0]VEL,
	output wire [11:0]MAX_VEL, //variavel de armazenagem da velocidade maxima do sistema em rpm 
	output wire LLC, //variavel que realiza borda de descida a cada 1 segundos
	output wire [6:0]PWM_NOW, //PWM atual em porcentagem para controle do modulador
	output wire PROCESS_SIGNAL //intervalo de tempo de processamento





	);
	
	//declarando estruturas uteis
	wire STARTSTOP; //variavel de sinalizaçao para mediçaod a velocidade maxima
	wire CALL; //variavel de suporte para retomada do controle pos mensuraçao de rpm_max
	wire [11:0]TARGET; //rotaçao alvo em RMP
	wire [6:0]STEP; //passo de ajuste em RMP
	wire [4:0]CORE_INT; //intervalo de processamento em MS
	wire [1:0]PRIORITY; //variavel de sinalizaçao de prioridade
	wire [4:0]CORE_FREQ; //frequencia do sinal escolhida pelo usuario
	wire OPERAND; //variavel de suporte para o controle de ctr
	wire PIN; //variavel de conatrole do contador de mediçao
	wire [6:0]CNT_PWM;//variavel para controle de contador do modulador PWM
	wire [11:0]NUM_REV_S; //variavel de controle de armazenagem do numero de rotaçao por segundo
	wire PWM; //saida final do pwm
	wire [10:0]DIV; //variavel auxiliar de LLC, a cada 1 segundo. se o valor da frequencia for par, posedge, caso contrario, negedge
	wire [10:0]DIV_AUX; //variavel auxiliar de MAX_VEL_MEASURE, posedge a cada 2 segundos
	wire LLC2;
	wire [10:0]DIV_AUX2;
	parameter A = 100;

	


	//instanciando circuitos uteis
	
	//contador do pwm
	PWM_COUNTER PWM_COUNTER1(FR, RST, CNT_PWM); 
	
	//constante de 1s
	FR_KHZ_INST INST_FKHZ(.FR(FR), .RST(RST), .DIV(DIV), .DIV_AUX2(DIV_AUX2), .LLC(LLC), .LLC2(LLC2)); 
	
	//contador para uso de mensuraçao da velocidade maxima
	MAX_VEL_MEASURE MVM(FR, STARTSTOP, DIV_AUX, PIN); 
	
	//modulo de atualizaçao de variaveis
	CASELOG CASELOG1(.CLK(CLK), .RST(RST), .CALL(CALL), .VLR(VLR), .OPR(OPR), 
	.PRIORITY(PRIORITY), .OPERAND(OPERAND), .CORE_FREQ(CORE_FREQ), .TARGET(TARGET), 
	.STEP(STEP), .CORE_INT(CORE_INT));
	
	//modulo de meta de pwm/passo
	PWM_STEP PWM_STEP1(.PROCESS_SIGNAL(PROCESS_SIGNAL), .RST(RST), .STEP(STEP), .VEL(VEL), 
	.TARGET(TARGET), .PWM_NOW(PWM_NOW));
	
	//modulo que sjusta o tempo de processamento
	PROCESS_TIME_GEN PROCESS_TIME_GEN1(.LLC2(LLC2), .RST(RST), .CORE_INT(CORE_INT), .PROCESS_SIGNAL(PROCESS_SIGNAL));
	
	//modulo de mediçao da velocidade corrente
	RPM_MES RPM_MES1(.REV(REV), .RST(RST), .LLC(LLC), .NUM_REV_S(NUM_REV_S), .VEL(VEL), .FR(FR), .CORE_FREQ(CORE_FREQ));
	
	//modulo que direciona o pwm
	PWM_MANAGEM PWM_MANAGEM1(.OPERAND(OPERAND), .NUM_REV_S(NUM_REV_S), .FR(FR), .RST(RST), .PRIORITY(PRIORITY), 
	.CNT_PWM(CNT_PWM), .PWM_NOW(PWM_NOW), .PIN(PIN),	.PWM(PWM), .MAX_VEL(MAX_VEL), .CTR(CTR), 
	.STARTSTOP(STARTSTOP), .CALL(CALL));
	
	//modulo que converte a frequencia aplicada em segundos
	DIV_GEN DIV_GEN1(.A(A), .CORE_FREQ(CORE_FREQ), .RST(RST), .DIV(DIV), .DIV_AUX(DIV_AUX), .DIV_AUX2(DIV_AUX2));
	
				
	
endmodule 