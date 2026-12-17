	
	global	RPM_Max;
	global	RPM_Goal;
	global	PWM_Pass;
	global	PWM_pstOn;
	global	RPM_Ctrl;
	global	Process_Time;

	global	Rev_Cnt;
	global	Stk_Reload;

	global	Layout_N;
	global	Event;
	global	StateMachi_N;
		
	global	Vt_ASCII;
	global	Index;
	global	Cnt;
	global	ConstCommand;
	global	Position;
		
	global	BitsLSB;
	global	BitsMSB;
		
	global	Up;
	global	Down;
	global	Left;
	global	Right;
	global	Confirm;
	global	Update;
		
	global	LCD_Old;
		
	global	RPM_Current;
	global	PWM_Current;
		
	global	BCD_RPM_Max;
	global	BCD_RPM_Current;
	global	BCD_RPM_Goal;
	global	BCD_PWM_Pass;
	global	BCD_PWM_Current;
	global	BCD_Process_Time;
	global	LCD_EditOn;
		
	global	BlinkT2;
	global	BlinkT3;
	global	BlinkT4;
	global	BlinkT5;
	global	BlinkT6;	
		
	global	BlinckOn;
		
	global	Msk_RPM_Goal;
	global	Msk_PWM_Pass;
	global	Msk_PWM_Current;
	global	Msk_Process_Time;
		
	global	_VarsInit;
		
	global	UpdateFlag;
		
	global	ADC_On;
		
	global	StkUpdateRqst;
	global	Stk_Adc_Flag;
	global	Stk_PWM_Flag;

		
;_______________________________________________________________

	area	_vars_data, data, readwrite;
		
;declarando as variáveis de controle do programa principal
;variaveis simbolicas de controle
RPM_Max	space	2;
RPM_Current	space	2;
RPM_Goal	space	2;
PWM_Pass	space	2;
PWM_pstOn	space	2;
PWM_Current	space	2;
RPM_Ctrl	space	2;
Process_Time	space	2;
	
;variaveis efetivas de controle, atualizadas em SAV
Msk_RPM_Goal		space	2;
Msk_PWM_Pass		space	2;
Msk_PWM_Current	space	2;
Msk_Process_Time	space	2;

Rev_Cnt	space	2;---contadpor de revoluções
Stk_Reload	space	1;---flag de overflow do systick

Layout_N	space	1;---controle de layout do LCD
Event	space	1;---controle de detecção de evento de botoes
StateMachi_N	space	1;---controle de estado
	
LCD_Old	space	1;---controole de gasto de processamento
UpdateFlag	space	1;---indica se houve atualização no valor de alguma variavel
	
LCD_EditOn	space	1;---controole de gasto de processamento
BlinkT2	space	1;---controole de gasto de processamento
BlinkT3	space	1;---controole de gasto de processamento
BlinkT4	space	1;---controole de gasto de processamento
BlinkT5	space	1;---controole de gasto de processamento
BlinkT6	space	1;---controole de gasto de processamento
	
BlinckOn	space	1;---controole de gasto de processamento
	
ADC_On	space	1;---controole de gasto de processamento
	
StkUpdateRqst	space	1;---flag que diz ao stk quando atualizar seu load
Stk_Adc_Flag	space	1;---controle de tempo do adc pra atualizar flag que sinaliza atualização do LCD
Stk_PWM_Flag	space	1;---controle de tempo do PWM

;_____________________________________________________

;declarando variaveis de controle de teclas

Up	space	1;
Down	space	1;
Left	space	1;
Right	space	1;
Confirm	space	1;
Update	space	1;


;_____________________________________________________




;declarando o vetor da lista de index
Vt_ASCII	space	16;
	
;declarando a variável de controle index
Index	space	1;

;declarando variavel de controle manual de posicao no LCD
Cnt	space	1;
	
;declarando variavel de controle de vetor de caractere personalizado no LCD
ConstCommand	space	1;
	
;declarando variavel de controle manual de posição no LCD
Position	space	1;

;_____________________________________________________

;variaveis de controle de conversoa interna do LCD

BitsLSB	space	4
BitsMSB	space	4;
	
;_____________________________________________________

;variaveis de conversao BCD

BCD_RPM_Max		space	2;
BCD_RPM_Current	space	2;
BCD_RPM_Goal		space	2;
BCD_PWM_Pass		space	2;
BCD_PWM_Current	space	2;
BCD_Process_Time	space	2;
	
;_______________________________________________________________


	area	_vars_code, code, readonly;
		
		
_VarsInit
;inicializa as variaveis

;preservando registros
	push	{r0, r1, r14};

;inicializando RPM_Max
	ldr	r0, =RPM_Max;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando RPM_Goal
	ldr	r0, =RPM_Goal;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando PWM_Pass
	ldr	r0, =PWM_Pass;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando PWM_pstOn
	ldr	r0, =PWM_pstOn;
	mov	r1, #0;
	strb	r1, [r0];

;inicializando RPM_Ctrl
	ldr	r0, =RPM_Ctrl;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando Process_Time
	ldr	r0, =Process_Time;
	mov	r1, #1;
	strh	r1, [r0];
	
;inicializando Rev_Cnt
	ldr	r0, =Rev_Cnt;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando Stk_Reload---!!!!!!!!!!!!!!
	ldr	r0, =Stk_Reload;
	mov	r1, #0;
	strb	r1, [r0];
	
;inicializando Layout_N
	ldr	r0, =Layout_N;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Event
	ldr	r0, =Event;
	mov	r1, #19;---==NOPP
	strb	r1, [r0];
	
;inicializando StateMachi_N
	ldr	r0, =StateMachi_N;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Up
	ldr	r0, =Up;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Down
	ldr	r0, =Down;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Left
	ldr	r0, =Left;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Right
	ldr	r0, =Right;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Confirm
	ldr	r0, =Confirm;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando Update
	ldr	r0, =Update;
	mov	r1, #1;
	strb	r1, [r0];
	
;inicializando LCD_Old
	ldr	r0, =LCD_Old;
	mov	r1, #0;
	strb	r1, [r0];
	
;inicializando RPM_Current 
	ldr	r0, =RPM_Current ;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando PWM_Current
	ldr	r0, =PWM_Current;
	mov	r1, #50;
	strh	r1, [r0];
	
;inicializando BCD_RPM_Max
	ldr	r0, =BCD_RPM_Max;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BCD_RPM_Current
	ldr	r0, =BCD_RPM_Current;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BCD_RPM_Goal
	ldr	r0, =BCD_RPM_Goal;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BCD_PWM_Pass
	ldr	r0, =BCD_PWM_Pass;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BCD_PWM_Current
	ldr	r0, =BCD_PWM_Current;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BCD_Process_Time;
	ldr	r0, =BCD_Process_Time;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando LCD_EditOn;
	ldr	r0, =LCD_EditOn;
	mov	r1, #0;
	strh	r1, [r0];
	
;inicializando BlinkT2;
	ldr	r0, =BlinkT2;
	mov	r1, #0xc8;
	strh	r1, [r0];
	
;inicializando UpdateFlag;
	ldr	r0, =UpdateFlag;
	mov	r1, #0x01;---começa com 1 para a inicialização do primeiro estado do LCD
	strh	r1, [r0];
	
;inicializando BlinkT3;
	ldr	r0, =BlinkT3;
	mov	r1, #0xc5;
	strh	r1, [r0];
	
;inicializando BlinkT4;
	ldr	r0, =BlinkT4;
	mov	r1, #0xc6;
	strh	r1, [r0];
	
;inicializando BlinkT5;
	ldr	r0, =BlinkT5;
	mov	r1, #0xc7;
	strh	r1, [r0];
	
;inicializando BlinkT6;
	ldr	r0, =BlinkT6;
	mov	r1, #0xca;
	strh	r1, [r0];
	
;inicializando BlinckOn;
	ldr	r0, =BlinckOn;
	mov	r1, #0x00;
	strh	r1, [r0];
	
;inicializando Msk_RPM_Goal;
	ldr	r0, =Msk_RPM_Goal;
	mov	r1, #500;
	strh	r1, [r0];
	
;inicializando Msk_PWM_Pass;
	ldr	r0, =Msk_PWM_Pass;
	mov	r1, #0x00;
	strh	r1, [r0];
	
;inicializando Msk_PWM_Current;
	ldr	r0, =Msk_PWM_Current;
	mov	r1, #50;
	strh	r1, [r0];
	
;inicializando Msk_Process_Time;
	ldr	r0, =Msk_Process_Time;
	mov	r1, #0x01;
	strh	r1, [r0];
	
;inicializando ADC_On;
	ldr	r0, =ADC_On;
	mov	r1, #0x00;
	strh	r1, [r0];

;inicializando Stk_Adc_Flag;
	ldr	r0, =Stk_Adc_Flag;
	mov	r1, #0x00;
	strh	r1, [r0];
	
;inicializando Stk_PWM_Flag;
	ldr	r0, =Stk_PWM_Flag;
	mov	r1, #0x00;
	strh	r1, [r0];

;retornando
	pop	{r0, r1, r14};
	bx	r14;

;_____________________________________________________


	end;





