	include	_STM32F103C8_Address.s;
	
	global	LCD_Update;
		
	extern	LCD_Data_New;
	extern	LCD_Data;
	extern	LCD_Command;
	extern	LCD_Clear;
		
	extern	AuxT01
	extern	AuxT02
	extern	AuxT03
	extern	AuxT04
	extern	AuxT05
	extern	AuxT06
		
	extern	RPM_Max;
	extern	RPM_Goal;
	extern	PWM_Pass;
	extern	PWM_pstOn;
	extern	RPM_Ctrl;
	extern	Process_Time;

	extern	Rev_Cnt;
	extern	Stk_Reload;

	extern	Layout_N;
	extern	Event;
	extern	StateMachi_N;
		
	extern	Position;
		
	extern	Up;
	extern	Down;
	extern	Left;
	extern	Right;
	extern	Confirm;
	extern	Update;
		
	extern	LCD_Old;
		
	extern	BCD_RPM_Max;
	extern	BCD_RPM_Current;
	extern	BCD_RPM_Goal;
	extern	BCD_PWM_Pass;
	extern	BCD_PWM_Current;
	extern	BCD_Process_Time;
		
	extern	RPM_Current;
	extern	PWM_Current;
		
	extern	BCD_Convert;
		
	extern	LCD_EditOn;
	
	extern	BlinkT2;
	extern	BlinkT3;
	extern	BlinkT4;
	extern	BlinkT5;
	extern	BlinkT6;
		
	extern	Msk_RPM_Goal;
	extern	Msk_PWM_Pass;
	extern	Msk_PWM_Current;
	extern	Msk_Process_Time;
		
	extern	BlinckOn;
		
	extern	UpdateFlag;
	extern	StkUpdateRqst;
		

;_______________________________________________________________



	area	LCD_Update_Code, code, readonly;


;verifica o estado da tela e atualiza o LCD
LCD_Update

;preservando registros
	push	{r0 - r2, r14};
	
;redefinindo position
	ldr	r0, =Position;
	mov	r1, #0xcf;
	strb	r1, [r0];

;carregando valor de Layout_N
	ldr	r0, =Layout_N;
	ldrb	r1, [r0];
	
;descobrindo o estado da tela
	cmp	r1, #1;
	beq	case_T01;
	
	cmp	r1, #2;
	beq	case_T02;
	
	cmp	r1, #3;
	beq	case_T03;
	
	cmp	r1, #4;
	beq	case_T04;
	
	cmp	r1, #5;
	beq	case_T05;
	
	cmp	r1, #6;
	beq	case_T06;
	
;entra em loop em caso de valor fora da faixa
pklu	b	pklu;

;_________________________
;---------------------------------------------------------
;verificando o numero da tela atual
case_T01
	bl	Case_T01Aux;
	b	luend;

;---------------------------------------------------------
case_T02
	bl	Case_T02Aux;
	b	luend;
;---------------------------------------------------------
case_T03
	bl	Case_T03Aux;
	b	luend;
;---------------------------------------------------------
case_T04
	bl	Case_T04Aux;
	b	luend;
;---------------------------------------------------------
case_T05
	bl	Case_T05Aux;
	b	luend;
;---------------------------------------------------------
case_T06
	bl	Case_T06Aux;
	b	luend;
;---------------------------------------------------------

luend
;retornando
	
	pop	{r0 - r2, r14};
	bx	r14;
	
;__________________________________________________




























;_____________________________________________________
;espaço para desenvolvimento dos cases
Case_T01Aux

;preservando registros
	push	{r0 - r2, r14};

;verificando estado anterior, se for igual nao atualiza o estado
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ct10;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
ct10
;verificando se a tela ja pode ser atualizada
	ldr	r0, =Stk_Reload;
	ldrb	r1, [r0];
	
	cmp	r1, #1;
	bne	ct1end;
	
;conversao BCD das variaveis em uso
	mov	r1, #0x00;
	strb	r1, [r0];----zerando flag
	ldr	r0, =RPM_Current;
	ldr	r1, =BCD_RPM_Current;
	bl	BCD_Convert;
	
	ldr	r0, =RPM_Max;
	ldr	r1, =BCD_RPM_Max;
	bl	BCD_Convert;
	
	ldr	r0, =Msk_PWM_Current;
	ldr	r1, =BCD_PWM_Current;
	bl	BCD_Convert;
	
;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT01;
	
;zerando flag de atualização
	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];

ct1end
	pop	{r0 - r2, r14};
	bx	r14;

;------------------------------------------------------------
Case_T02Aux

;preservando registros
	push	{r0 - r4, r14};

;verificando estado anterior, se for igual pula a reinicialização de display
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ctesp1;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
ctesp0	
;conversao BCD das variaveis em uso
	ldr	r0, =RPM_Goal;
	ldr	r1, =BCD_RPM_Goal;
	bl	BCD_Convert;
	
;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT02;
	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];---reseta a flag

ctesp1
;verificando se o modo edição esta habilitado
	ldr	r0, =LCD_EditOn;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	ctesp2;
;se esrtiver, liga o blink e seta sua posição
;habilitando o blinck e sinalizando essa operação
	ldr	r3, =BlinckOn;
	mov	r4, #0x01;
	strb	r4, [r3];
	mov	r2, #0x0f;
	bl	LCD_Command;
	
;setando posição
	ldr	r0, =BlinkT2;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
	ldr	r0, =UpdateFlag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	beq	ctesp0;--se a flag sinaliza, atualiza display

	b	ctespend;
ctesp2
;desabilitando o blinck
	bl	Blinck_CheckOff;
ctespend
	pop	{r0 - r4, r14};
	bx	r14;
	
;------------------------------------------------------------

Case_T03Aux

;preservando registros
	push	{r0 - r4, r14};
	
;verificando estado anterior, se for igual pula a reinicialização de display
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ct3esp1;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
	
ct3esp0
;conversao BCD das variaveis em uso
	ldr	r0, =PWM_Pass;
	ldr	r1, =BCD_PWM_Pass;
	bl	BCD_Convert;
	
;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT03;

	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];---reseta a flag

ct3esp1
;verificando se o modo edição esta habilitado
	ldr	r0, =LCD_EditOn;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	ct3esp2;
;se esrtiver, liga o blink e seta sua posição
;habilitando o blinck e sinalizando essa operação
	ldr	r3, =BlinckOn;
	mov	r4, #0x01;
	strb	r4, [r3];
	mov	r2, #0x0f;
	bl	LCD_Command;
	
;setando posição
	ldr	r0, =BlinkT3;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
	ldr	r0, =UpdateFlag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	beq	ct3esp0;--se a flag sinaliza, atualiza display

	b	ct3aend;
ct3esp2
;desabilitando o blinck
	bl	Blinck_CheckOff;
ct3aend
	pop	{r0 - r4, r14};
	bx	r14;
	
;------------------------------------------------------------

Case_T04Aux

;preservando registros
	push	{r0 - r4, r14};
	
;verificando estado anterior, se for igual pula a reinicialização de display
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ct4esp1;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
	
ct4esp0
;conversao BCD das variaveis em uso
	ldr	r0, =Process_Time;
	ldr	r1, =BCD_Process_Time;
	bl	BCD_Convert;
	
;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT04;
	
	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];---reseta a flag

ct4esp1
;verificando se o modo edição esta habilitado
	ldr	r0, =LCD_EditOn;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	ct4esp2;
;se esrtiver, liga o blink e seta sua posição
;habilitando o blinck e sinalizando essa operação
	ldr	r3, =BlinckOn;
	mov	r4, #0x01;
	strb	r4, [r3];
	mov	r2, #0x0f;
	bl	LCD_Command;
	
;setando posição
	ldr	r0, =BlinkT4;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
	ldr	r0, =UpdateFlag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	beq	ct4esp0;--se a flag sinaliza, atualiza display

	b	ct4aend;
ct4esp2
;desabilitando o blinck
	bl	Blinck_CheckOff;
ct4aend
	pop	{r0 - r4, r14};
	bx	r14;
	
;------------------------------------------------------------

Case_T05Aux

;preservando registros
	push	{r0 - r4, r14};
	
;verificando estado anterior, se for igual pula a reinicialização de display
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ct5esp1;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
	
ct5esp0
;conversao BCD das variaveis em uso
;	ldr	r0, =PWM_pstOn;
;	ldr	r1, =BCD_PWM_pstOn;
;	bl	BCD_Convert;
;---variavel binario, nao precisa de conversão

;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT05;
	
	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];---reseta a flag

ct5esp1
;verificando se o modo edição esta habilitado
	ldr	r0, =LCD_EditOn;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	ct5esp2;
;se esrtiver, liga o blink e seta sua posição
;habilitando o blinck e sinalizando essa operação
	ldr	r3, =BlinckOn;
	mov	r4, #0x01;
	strb	r4, [r3];
	mov	r2, #0x0f;
	bl	LCD_Command;
	
;setando posição
	ldr	r0, =BlinkT5;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
	ldr	r0, =UpdateFlag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	beq	ct5esp0;--se a flag sinaliza, atualiza display

	b	ct4aend;
ct5esp2
;desabilitando o blinck
	bl	Blinck_CheckOff;


ct5aend
	pop	{r0 - r4, r14};
	bx	r14;
	
;------------------------------------------------------------

Case_T06Aux

;preservando registros
	push	{r0 - r4, r14};
	
;verificando estado anterior, se for igual pula a reinicialização de display
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	ldr	r0, =LCD_Old;
	ldrb	r2, [r0];
	cmp	r1, r2;
	beq	ct6esp1;
	
;se o estado anterior for diferente, atualiza estado
	mov	r2, r1;
	strb	r2, [r0];
	
ct6esp0
;conversao BCD das variaveis em uso
;	ldr	r0, =PWM_pstOn;
;	ldr	r1, =BCD_PWM_pstOn;
;	bl	BCD_Convert;
;---variavel binario, nao precisa de conversão
	
;enviando layout do LCD atraves do rotulo auxiliar
	bl	LCD_Clear;
	bl	AuxT06;
	
	ldr	r0, =UpdateFlag;
	mov	r1, #0x00;
	strb	r1, [r0];---reseta a flag

ct6esp1
;verificando se o modo edição esta habilitado
	ldr	r0, =LCD_EditOn;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	ct6esp2;
;se esrtiver, liga o blink e seta sua posição
;habilitando o blinck e sinalizando essa operação
	ldr	r3, =BlinckOn;
	mov	r4, #0x01;
	strb	r4, [r3];
	mov	r2, #0x0f;
	bl	LCD_Command;
	
;setando posição
	ldr	r0, =BlinkT6;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
	ldr	r0, =UpdateFlag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	beq	ct6esp0;--se a flag sinaliza, atualiza display

	b	ct6aend;
ct6esp2
;desabilitando o blinck
	bl	Blinck_CheckOff
	
ct6aend
	pop	{r0 - r4, r14};
	bx	r14;
	
;------------------------------------------------------------

;_____________________________________________________

Blinck_CheckOff

;preservando registros
	push	{r0, r2, r14};

;verifica se o blick ja foi desabilitado
	ldr	r0, =BlinckOn;
	ldrb	r2, [r0];
	
	cmp	r2, #0x01;
	beq	bc1;
	b	bcend;
	
bc1
	mov	r2, #0x0c;
	bl	LCD_Command
	mov	r2, #0x00;
	strb	r2, [r0];
bcend
	pop	{r0, r2, r14};
	bx	r14;

;_____________________________________________________


	end;

