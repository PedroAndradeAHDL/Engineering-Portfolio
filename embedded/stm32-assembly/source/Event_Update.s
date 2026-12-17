	include	_STM32F103C8_Address.s;

	global	Kp_read;
	
	extern	RPM_Max;
	extern	RPM_Goal;
	extern	PWM_Pass;
	extern	PWM_pstOn;
	extern	PWM_Current;
	extern	RPM_Ctrl;
	extern	Process_Time;
		
	extern	Delayms;
	extern	Delay500us;

	extern	Rev_Cnt;
	extern	Stk_Reload;

	extern	Layout_N;
	extern	Event;
	extern	StateMachi_N;
		
	extern	Delayms;
		
	extern	Up;
	extern	Down;
	extern	Left;
	extern	Right;
	extern	Confirm;
	extern	Update;
		
	extern	LCD_EditOn;
		
	extern	LCD_Command;
		
	extern	BlinkT2;
	extern	BlinkT3;
	extern	BlinkT4;
	extern	BlinkT5;
	extern	BlinkT6;
		
	extern	Msk_RPM_Goal;
	extern	Msk_PWM_Pass;
	extern	Msk_PWM_Current;
	extern	Msk_Process_Time;
	extern	StkUpdateRqst;
		
	extern	UpdateFlag;
		
;_______________________________________________________________

		
		
	area	Event_Update_Code, code, readonly;
		

;____________________________________________________

;por reset, os pino PB12, PB13, PB14, PB15, PC13 e PC14 
;já estão definidos como input floating
;logo, uma rotina de inicialização de teclado é dispensada
;____________________________________________________

Kp_read

;le o teclado e atualiza o evento associado
;a flag de evento devera ser atualizada pela maquina de estado apos atuar sobre ele

;preservando registros
	push	{r0 - r3, r5, r14};

;lendos os botões de PORTB
	ldr	r0, =gpiob_base;
	
PB15
;chamando debounce
	mov	r2, #0x8000;
	ldr	r5, =Right;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	PB14;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #SWR;
	strb	r1, [r0]
	b	endkr;
PB14
;chamando debounce
	mov	r2, #0x4000;
	ldr	r5, =Left;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	PB12;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #SWL;
	strb	r1, [r0]
	b	endkr;
PB12
;chamando debounce
	mov	r2, #0x1000;
	ldr	r5, =Up;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	PB13;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #SWUP;
	strb	r1, [r0]
	b	endkr;
PB13
;chamando debounce
	mov	r2, #0x2000;
	ldr	r5, =Down;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	PC14;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #SWDOWN;
	strb	r1, [r0]
	b	endkr;

	
PC14
;lendo os botões de PORTC	
	ldr	r0, =gpioc_base;
	
;chamando debounce
	mov	r2, #0x4000;
	ldr	r5, =Confirm;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	PC13;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #ENTER;
	strb	r1, [r0]
	b	endkr;
PC13
;chamando debounce
	mov	r2, #0x2000;
	ldr	r5, =Update;
	bl	Kp_Debounce
	
	cmp	r2, #0x00;
	
	beq	endkr1;
	
;se o debouncing confirmou, atualiza o respectivo evento;
	ldr	r0, =Event;
	mov	r1, #SAV;
	strb	r1, [r0]
	b	endkr;

endkr1
	ldr	r0, =Event;
	mov	r1, #NOPP;
	strb	r1, [r0]

endkr

;com o evento atualizado, atualiza o estado
	bl	State_Update;
	
;retornando
	pop	{r0 - r3, r5, r14};
	bx	r14;

;____________________________________________________

Kp_Debounce
;subrotina interna de debouncign
;recebe em r0 o endereço base do gpio
;recebe em r2 o bit da tecla a ser testada
;recebe em r5 o endereço do estado anteior da tecla

;preservando registros
	push	{r0, r1, r3 - r5, r14};

;verificando se foi apertada
	ldr	r1, [r0, #gpiob_idr];
	ands	r1, r2;
	
	bne	pk1kd;
;foi apertada, mas ja estava? se sim, pula o debounce
	ldrb	r4, [r5]
	cmp	r4, #0x00;
	beq	pk1kd

;debouncing de 7ms
	mov	r1, r2;
	mov	r2, #50;
	bl	Delayms;
	
;testando de novo
	ldr	r3, [r0, #gpiob_idr];
	mov	r2, r1;
	ands	r3, r2;
	
	beq	pk0kd;
pk1kd
	eor	r4, #0x01;---troca
	strb	r4, [r5];
	mov	r2, #0x00;
	b	endkd;
	
pk0kd
;foi apertada, sinalizando em r2 e atualizando estado anterior
	mov	r2, #0x01;
	eor	r4, #0x01;---troca
	strb	r4, [r5];
endkd
	
;retornando
	
	pop	{r0, r1, r3 - r5, r14};
	bx	r14;

;_______________________________________________________________________________________

State_Update
;subrotina interna de atualização da variavel de 
;estado em função do evento registrado

;preservando registros
	push	{r0 - r6, r14};

;carregando a variavel de estado
	ldr	r0, =StateMachi_N;
	ldrb	r1, [r0];
	
;carregando a variavel de evento
	ldr	r5, =Event;
	ldrb	r2, [r5];
	
;carregando a variavel de controle de tela
	ldr	r3, =Layout_N;
	ldrb	r4, [r3];
	
;------------------------------------
case_Tela01_Nav;
;verificando o estado atual
	cmp	r1, #Tela01_Nav;
	bne	case_Tela02_Nav;
	bl	case_Tela01_NavAux;
	b	suend;
;------------------------------------
case_Tela02_Nav;
;verificando o estado atual
	cmp	r1, #Tela02_Nav;
	bne	case_Tela03_Nav;
	bl	case_Tela02_NavAux;
	b	suend;
;------------------------------------
case_Tela03_Nav;
;verificando o estado atual
	cmp	r1, #Tela03_Nav;
	bne	case_Tela04_Nav;
	bl	case_Tela03_NavAux;
	b	suend;
;------------------------------------
case_Tela04_Nav;
;verificando o estado atual
	cmp	r1, #Tela04_Nav;
	bne	case_Tela05_Nav;
	bl	case_Tela04_NavAux;
	b	suend;

;------------------------------------
case_Tela05_Nav;
;verificando o estado atual
	cmp	r1, #Tela05_Nav;
	bne	case_Tela06_Nav;
	bl	case_Tela05_NavAux;
	b	suend;
	
;------------------------------------
case_Tela06_Nav;
;verificando o estado atual
	cmp	r1, #Tela06_Nav;
	bne	case_Tela02_Edit;
	bl	case_Tela06_NavAux;
	b	suend;

;------------------------------------

case_Tela02_Edit;
;verificando o estado atual
	cmp	r1, #Tela02_Edit;
	bne	case_Tela03_Edit;
	bl	case_Tela02_EditAux;
	bne	suend;
	
;------------------------------------
case_Tela03_Edit;
;verificando o estado atual
	cmp	r1, #Tela03_Edit;
	bne	case_Tela04_Edit;
	bl	case_Tela03_EditAux;
	bne	suend;

;------------------------------------
case_Tela04_Edit;
;verificando o estado atual
	cmp	r1, #Tela04_Edit;
	bne	case_Tela05_Edit;
	bl	case_Tela04_EditAux;
	bne	suend;
;------------------------------------
case_Tela05_Edit;
;verificando o estado atual
	cmp	r1, #Tela05_Edit;
	bne	case_Tela06_Edit;
	bl	case_Tela05_EditAux;
	bne	suend;
;------------------------------------
case_Tela06_Edit;
;verificando o estado atual
	cmp	r1, #Tela06_Edit;
	bne	suend;
	bl	case_Tela06_EditAux;
;------------------------------------
suend

;verificando se SAV foi pressionado
	cmp	r2, #SAV;
	bne	suend2;
	bl	SaveState;
	
suend2
	pop	{r0 - r6, r14};
	bx	r14;

;______________________________________________________________________________________

LimitPositionCheck
;recebe em r0 o endereço da variavel de posição do blink
;recebe em r2 o evento
;recebe em r3 limite esquerdo
;recebe em r4 o limite direito
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x01;
	strb	r6, [r5];

ct2e0
;--------------
;verificando se o evento é válido
	cmp	r2, #SWL;
	bne	ct2e1;
;verificando limite esquerdo
	ldrb	r6, [r0];
	cmp	r6, r3;
	beq	lpcend;
	add	r6, #0x01;
	strb	r6, [r0];
;debounce interno
	bl	PseuDebounce;
;--------------
ct2e1
	cmp	r2, #SWR;
	bne	lpcend;
;verificando limite direito
	ldrb	r6, [r0];
	cmp	r6, r4;
	beq	lpcend;
	sub	r6, #0x01;
	strb	r6, [r0];
;debounce interno
	bl	PseuDebounce;

lpcend
	pop	{r0 - r6, r14};
	bx	r14;
;_________________________________________________________	

PseuDebounce
;debounce interno
	push	{r2, r14};
	mov	r2, #125;
	bl	Delayms;
	pop	{r2, r14};
	bx	r14;

;___________________________________________________________

IncDecVar
;recebe em r0 o endereço da variavel a ser alterada
;recebe em r3: 0 para decremento, 1 para incremento
;recebe em r4 o limite da variavel
;recebe em r1 o valor do incremento/decremento

;preservando registros
	push	{r0 - r4, r14};
	
;debounce interno
	bl	PseuDebounce;

;carregando a variavel
	ldrh	r2, [r0];
	
;ve se a operação é incremento ou decremento
	cmp	r3, #0x00;
	beq	idv1
;incrementa variavel
	adds	r2, r1;
	cmp	r2, r4;
	bpl	idvend1;---se r6 for maior, nem atualiza
	b	idvend0;

idv1
;descrementa variavel
	subs	r2, r1;
	cmp	r2, #0x00;
	bmi	idvend1;---se r6 for menor, nem atualiza
idvend0
	strh	r2, [r0];
	ldr	r0, =UpdateFlag;
	mov	r2, #1;---sinalizando flag de atualização de variavel
	strb	r2, [r0];
idvend1
	pop	{r0 - r4, r14};
	bx	r14;


;____________________________________________________

LimitPositionCheckForT5
;recebe em r2 o evento
	push	{r0 - r6, r14};
	ldr	r3, =BlinkT5;
	
;se esse for o estado, entra
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x01;
	strb	r6, [r5];
	
;debounce interno
	bl	PseuDebounce;
;--------------
;verificando se o evento é válido
	cmp	r2, #SWL;
	bne	ct2e11;
;verificando limite esquerdo
	ldrb	r6, [r3];
	cmp	r6, #0xc7;
	beq	lpcend2;---se aperto pra esquerda e nao esta em 0xcx, entao verifica limite da linha debaixo
	ldrb	r4, [r3];
	cmp	r4, #0x8f;
	beq	lpcend1;--se estiver no limite, vai pra linha de cima
	add	r4, #0x04;--se nao estiver, mudas posição
	strb	r4, [r3];
	
;--------------
ct2e11
	cmp	r2, #SWR;
	bne	lpcend2;

;debounce interno
	bl	PseuDebounce;
;verificando limite direito
	ldrb	r6, [r3];
	cmp	r6, #0x83;
	beq	lpcend2;---se nao esta em 0x83, verifica 0xc7
	cmp	r6, #0xc7;
	beq	lpcend0;---se estiver em c7, muda linha
	sub	r6, #0x04;---se nao estiver, entao atualiza
	strb	r6, [r3];

	b	lpcend2;
lpcend0
	mov	r4, #0x8f;
	strb	r4, [r3];
	b	lpcend2;
lpcend1
	mov	r4, #0xc7;
	strb	r4, [r3];
lpcend2
	pop	{r0 - r6, r14};
	bx	r14;
;_________________________________________________________

LimitPositionCheckForT6
;recebe em r2 o evento
	push	{r0 - r6, r14};
	ldr	r3, =BlinkT6;
	
;se esse for o estado, entra
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x01;
	strb	r6, [r5];
	
;debounce interno
	bl	PseuDebounce;
;--------------
;verificando se o evento é válido
	cmp	r2, #SWL;
	bne	ct2e111;
;verificando limite esquerdo
	ldrb	r6, [r3];
	cmp	r6, #0xca;
	beq	lpcend22;
	add	r6, #0x07;--se nao estiver, mudas posição
	strb	r6, [r3];
	b	lpcend22;
	
;--------------
ct2e111
	cmp	r2, #SWR;
	bne	lpcend22;
;verificando limite direito
	ldrb	r6, [r3];
	cmp	r6, #0xc3;
	beq	lpcend22;
	sub	r6, #0x07;
	strb	r6, [r3];
	b	lpcend22;
lpcend22
	pop	{r0 - r6, r14};
	bx	r14;
;_________________________________________________________	














;________________________________________________________


	LTORG;

;________________________________________________________















;____________________________________________________
;espaço para o desenvolvimento dos cases
;------------------------------------------------------------
case_Tela01_NavAux

;preservando registros
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
	cmp	r2, #SWR;
	bne	ct1end;
	
;se o evento de ativação for valido, entra

;verificando RPM_Ctrl
	ldr	r5, =RPM_Ctrl;
	ldrh	r6, [r5];
	cmp	r6, #0x01;
	bne	ct11;
	
;atualizando a variavel de tela
	add	r4, #0x03;
	strb	r4, [r3];
;atualizando o estado
	mov	r1, #Tela04_Nav;
	strb	r1, [r0];
	b	ct1end;
ct11
;atualizando a variavel de tela
	add	r4, #0x01;
	strb	r4, [r3];
;atualizando o estado
	mov	r1, #Tela02_Nav;
	strb	r1, [r0];

ct1end
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela02_NavAux

;preservando registros
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
ct21
	cmp	r2, #SWR;
	bne	ct22;
	add	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela03_Nav;
	strb	r1, [r0];
	b	suend;
	
ct22
	cmp	r2, #SWL;
	bne	ct23;
	sub	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela01_Nav;
	strb	r1, [r0];
	b	suend;
	
ct23
	cmp	r2, #ENTER;
	bne	ctend;
	mov	r1, #Tela02_Edit;
	strb	r1, [r0];
;atualizando variavel de controle de edição de tela
	ldr	r0, =LCD_EditOn;
	mov	r1, #0x01;
	strb	r1, [r0];
ctend
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela03_NavAux

;preservando registros
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
ct31
	cmp	r2, #SWR;
	bne	ct32;
	add	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela04_Nav;
	strb	r1, [r0];
	b	suend;
	
ct32
	cmp	r2, #SWL;
	bne	ct33;
	sub	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela02_Nav;
	strb	r1, [r0];
	b	suend;
	
ct33
	cmp	r2, #ENTER;
	bne	ct3end;
	mov	r1, #Tela03_Edit;
	strb	r1, [r0];
;atualizando variavel de controle de edição de tela
	ldr	r0, =LCD_EditOn;
	mov	r1, #0x01;
	strb	r1, [r0];
ct3end
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela04_NavAux

;preservando registros
	push	{r0 - r6, r14};

;carregando RPM_Ctrl
	ldr	r5, =RPM_Ctrl;
	ldrh	r6, [r5];
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
ct41
	cmp	r2, #SWR;
	bne	ct42;
;verificando RPM_Ctrl
	cmp	r6, #0x01;
	bne	ct41s;---
	add	r4, #0x02;
	strb	r4, [r3];
	mov	r1, #Tela06_Nav;
	strb	r1, [r0];
	b	ct4end;
ct41s	
	add	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela05_Nav;
	strb	r1, [r0];
	b	ct4end;
	
ct42
	cmp	r2, #SWL;
	bne	ct43;
;verificando RPM_Ctrl
	cmp	r6, #0x01;
	bne	ct42s;
	sub	r4, #0x03;
	strb	r4, [r3];
	mov	r1, #Tela01_Nav;
	strb	r1, [r0];
	b	ct4end;
ct42s
	sub	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela03_Nav;
	strb	r1, [r0];
	b	ct4end;
	
ct43
	cmp	r2, #ENTER;
	bne	ct4end;
	mov	r1, #Tela04_Edit;
	strb	r1, [r0];
;atualizando variavel de controle de edição de tela
	ldr	r0, =LCD_EditOn;
	mov	r1, #0x01;
	strb	r1, [r0];
ct4end	
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela05_NavAux

;preservando registros
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
ct51
	cmp	r2, #SWR;
	bne	ct52;
	add	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela06_Nav;
	strb	r1, [r0];
	b	ct5end;
	
ct52
	cmp	r2, #SWL;
	bne	ct53;
	sub	r4, #0x01;
	strb	r4, [r3];
	mov	r1, #Tela04_Nav;
	strb	r1, [r0];
	b	ct5end;
	
ct53
	cmp	r2, #ENTER;
	bne	ct5end;
	mov	r1, #Tela05_Edit;
	strb	r1, [r0];
;atualizando variavel de controle de edição de tela
	ldr	r0, =LCD_EditOn;
	mov	r1, #0x01;
	strb	r1, [r0];
ct5end
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela06_NavAux

;preservando registros
	push	{r0 - r6, r14};
	
;se esse for o estado, entra
;verificando se o evento de ativação é válido
	cmp	r2, #SWL;
	bne	ct61;
	
;se o evento de ativação for valido, entra

;verificando RPM_Ctrl
	ldr	r5, =RPM_Ctrl;
	ldrh	r6, [r5];
	cmp	r6, #0x01;
	bne	ct61s;
	
	sub	r4, #0x02;
	strb	r4, [r3];
;atualizando o estado
	mov	r1, #Tela04_Nav;
	strb	r1, [r0];
	b	ct6end;
ct61s
;atualizando a variavel de tela
	sub	r4, #0x01;
	strb	r4, [r3];
;atualizando o estado
	mov	r1, #Tela05_Nav;
	strb	r1, [r0];
	b	ct6end;
ct61	
	cmp	r2, #ENTER;
	bne	ct6end;
	mov	r1, #Tela06_Edit;
	strb	r1, [r0];
;atualizando variavel de controle de edição de tela
	ldr	r0, =LCD_EditOn;
	mov	r1, #0x01;
	strb	r1, [r0];
ct6end
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela02_EditAux

;preservando registros
	push	{r0 - r6, r14};
	
;verificando posição do cursor e preparando o registro
	ldr	r5, =BlinkT2;
	ldrb	r6, [r5];
	cmp	r6, #0xc8
	bne	t2bc1
	mov	r1, #1000;
	b	ct02e1;
	
t2bc1	cmp	r6, #0xc7;
	bne	t2bc2;
	mov	r1, #100;
	b	ct02e1;
	
t2bc2	cmp	r6, #0xc6;
	bne	t2bc3;
	mov	r1, #10;
	b	ct02e1;
	
t2bc3	cmp	r6, #0xc5;
	bne	ct2e21ss;
	mov	r1, #1;
	b	ct02e1;
	
ct2e21ss	b	ct2e21ss;---entra em loop em caso de posição fora de faixa

ct02e1
;carregando parametros
;trata os eventos SWR e SWL
	ldr	r0, =BlinkT2;
;r2 já contem o evento
	mov	r3, #0xc8;
	mov	r4, #0xc5;
	bl	LimitPositionCheck;
	
;verificando se houve requisição de incremento/decremento na variavel
	cmp	r2, #SWUP;
	beq	ct02e2;
	cmp	r2, #SWDOWN;
	beq	ct02e0;
	b	ct02e4;---se nao foi apertadio nenhum, pula
	
ct02e0
	mov	r3, #0x00;
	b	ct02e3;
ct02e2
	mov	r3, #0x01;
ct02e3
	
;carregando parametrios
;trata os eventos SWUP e SWDOWN
	ldr	r0, =RPM_Goal;
;r3 ja carregado
;r1 ja carregado
	mov	r4, #9999;
	bl	IncDecVar;
	
;--------------------------------
;verificando ENTER
	
ct02e4
	cmp	r2, #ENTER;
	bne	ct02e5;
	
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x00;
	strb	r6, [r5];
	
;atualizando variavel de estado
	mov	r1, #Tela02_Nav;
	ldr	r0, =StateMachi_N;
	strb	r1, [r0];

	b	suend;
;--------------------------------	
ct02e5
	
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela03_EditAux

;preservando registros
	push	{r0 - r6, r14};
	
;verificando posição do cursor e preparando o registro
	ldr	r5, =BlinkT3;
	ldrb	r6, [r5];
	cmp	r6, #0xc5
	bne	t3bc1
	mov	r1, #10;
	b	ct03e1;
	
t3bc1	cmp	r6, #0xc4;
	bne	ct03e1;
	mov	r1, #1;
	b	ct03e1;
	
ct3e21ss	b	ct3e21ss;---entra em loop em caso de posição fora de faixa

ct03e1
;carregando parametros
;trata os eventos SWR e SWL
	ldr	r0, =BlinkT3;
;r2 já contem o evento
	mov	r3, #0xc5;
	mov	r4, #0xc4;
	bl	LimitPositionCheck;
	
;verificando se houve requisição de incremento/decremento na variavel
	cmp	r2, #SWUP;
	beq	ct03e2;
	cmp	r2, #SWDOWN;
	beq	ct03e0;
	b	ct03e4;---se nao foi apertadio nenhum, pula
	
ct03e0
	mov	r3, #0x00;
	b	ct03e3;
ct03e2
	mov	r3, #0x01;
ct03e3
	
;carregando parametrios
;trata os eventos SWUP e SWDOWN
	ldr	r0, =PWM_Pass;
;r3 ja carregado
;r1 ja carregado
	mov	r4, #100;
	bl	IncDecVar;
	
;--------------------------------
;verificando ENTER
	
ct03e4
	cmp	r2, #ENTER;
	bne	ct03e5;
	
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x00;
	strb	r6, [r5];
	
;atualizando variavel de estado
	mov	r1, #Tela03_Nav;
	ldr	r0, =StateMachi_N;
	strb	r1, [r0];

	b	suend;
;--------------------------------	
ct03e5
	
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela04_EditAux

;preservando registros
	push	{r0 - r6, r14};
	
;verificando posição do cursor e preparando o registro
	ldr	r5, =BlinkT4;
	ldrb	r6, [r5];
	cmp	r6, #0xc6;
	bne	ct4e21ss
	mov	r1, #1;
	b	ct04e1;
	
ct4e21ss	b	ct4e21ss;---entra em loop em caso de posição fora de faixa

ct04e1
;carregando parametros
;trata os eventos SWR e SWL
	ldr	r0, =BlinkT4;
	
;verificando se houve requisição de incremento/decremento na variavel
	cmp	r2, #SWUP;
	beq	ct04e2;
	cmp	r2, #SWDOWN;
	beq	ct04e0;
	b	ct04e4;---se nao foi apertadio nenhum, pula
	
ct04e0
	mov	r3, #0x00;
	b	ct04e3;
ct04e2
	mov	r3, #0x01;
ct04e3
	
;carregando parametrios
;trata os eventos SWUP e SWDOWN
	ldr	r0, =Process_Time;
;r3 ja carregado
;r1 ja carregado
	mov	r4, #6;---limita o tempo de operação a 5 segundos (6 - 1)
	bl	IncDecVar;
	
;verificando se Process_Time ficou em 0
	ldrh	r4, [r0];
	cmp	r4, #0x00;
	bne	ct04e4;
	mov	r4, #0x01;
	strh	r4, [r0];---se foi pra 0, volta pra 1
	
;--------------------------------
;verificando ENTER
	
ct04e4
	cmp	r2, #ENTER;
	bne	ct04e5;
	
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x00;
	strb	r6, [r5];
	
;atualizando variavel de estado
	mov	r1, #Tela04_Nav;
	ldr	r0, =StateMachi_N;
	strb	r1, [r0];

	b	suend;
;--------------------------------	
ct04e5	
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela05_EditAux

;preservando registros
	push	{r0 - r8, r14};
	
	ldr	r7, =PWM_Current;
	
;verificando posição do cursor e preparando o registro
	ldr	r0, =BlinkT5;
	ldrb	r6, [r0];
	cmp	r6, #0xc7;
	bne	case8f;--se nao estiver na linha de cima, verifica a posição e depois a linha debaixo em t5bc1
	mov	r1, #1;--se estiver, prepara valor de incremento
	ldrh	r8, [r7];
	b	t5bc1;
case8f
	cmp	r6, #0x8f;
	bne	case8b;
	mov	r8, #25;
	b	t5bc1;
case8b
	cmp	r6, #0x8b;
	bne	case87;
	mov	r8, #50;
	b	t5bc1;
case87
	cmp	r6, #0x87;
	bne	case83;
	mov	r8, #75;
	b	t5bc1;
case83
	cmp	r6, #0x83;
	bne	case84;
	mov	r8, #100;
	b	t5bc1;
case84
	ldrh	r8, [r7];
	
t5bc1
;r2 ja contem o evento
	bl	LimitPositionCheckForT5;
ct05exp
;verificando se houve requisição de incremento/decremento na variavel
	cmp	r2, #SWUP;
	beq	ct05e2;	
	cmp	r2, #SWDOWN;
	beq	ct05e0;
	b	ct05e4;---se nao foi apertadio nenhum, pula
	
ct05e0
	mov	r3, #0x00;
	b	ct05e3;
ct05e2
	mov	r3, #0x01;
ct05e3
	
;carregando parametrios
;trata os eventos SWUP e SWDOWN
	ldr	r0, =PWM_pstOn;
;r3 ja carregado
;r1 ja carregado
	mov	r4, #2;--variavel de controle, so pode ser 0 ou 1
	bl	IncDecVar;
	
;--------------------------------
;verificando ENTER
	
ct05e4
	cmp	r2, #ENTER;
	bne	ct05end;
	
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x00;
	strb	r6, [r5];
	
;atualizando variavel de estado
	mov	r1, #Tela05_Nav;
	ldr	r0, =StateMachi_N;
	strb	r1, [r0];
	
;verificando a requisição de atualização do PWM pre set
	ldr	r0, =PWM_pstOn;
	ldrb	r1, [r0];
	cmp	r1, #0x00;
	beq	ct05end;
	strh	r8, [r7];--se a vakriavel foi setada, atualiza o valor em memoria

	b	ct05end;
;--------------------------------	
ct05end
	pop	{r0 - r8, r14};
	bx	r14;
;------------------------------------------------------------

case_Tela06_EditAux

;preservando registros
	push	{r0 - r6, r14};
	
;verificando posição do cursor e preparando o registro
	ldr	r5, =BlinkT6;
	ldrb	r6, [r5];
	cmp	r6, #0xca
	bne	t6bc1
	mov	r4, #1;---1 é analogico
	b	ct06e1;
	
t6bc1	cmp	r6, #0xc3;
	bne	ct06e1;
	mov	r4, #0;---0 é PWM1
	
ct06e1
;carregando parametros
;trata os eventos SWR e SWL
	ldr	r0, =BlinkT6;
;r2 já contem o evento
	bl	LimitPositionCheckForT6;
	
;--------------------------------
;verificando ENTER

	cmp	r2, #ENTER;
	bne	ct06e5;
	
;atualizando variavel de edição de tela
	ldr	r5, =LCD_EditOn;
	mov	r6, #0x00;
	strb	r6, [r5];
	
;atualizando variavel de estado
	mov	r1, #Tela06_Nav;
	ldr	r0, =StateMachi_N;
	strb	r1, [r0];
	
;atualizando RPM_Ctrl
	ldr	r0, =RPM_Ctrl;
	strh	r4, [r0];

	b	suend;
;--------------------------------	
ct06e5	
	pop	{r0 - r6, r14};
	bx	r14;
;------------------------------------------------------------

	
;____________________________________________________

SaveState
;subrotinna de atualização de variaveis mascaradas 

;preservando registros
	push	{r0 - r2, r14};

;habilitando flag de requisição de atualização da variavel do systyck_load
	ldr	r0, =StkUpdateRqst;
	mov	r1, #0x01;
	strb	r1, [r0];
	
;atualizando Msk_RPM_Goal
	ldr	r0, =Msk_RPM_Goal;
	ldr	r2, =RPM_Goal;
	ldrh	r1, [r2];
	strh	r1, [r0];
	
;atualizando Msk_PWM_Pass
	ldr	r0, =Msk_PWM_Pass;
	ldr	r2, =PWM_Pass;
	ldrh	r1, [r2];
	strh	r1, [r0];
	
;atualizando Msk_Process_Time
	ldr	r0, =Msk_Process_Time;
	ldr	r2, =Process_Time;
	ldrh	r1, [r2];
	strh	r1, [r0];
	
;so atualiza Msk_PWM_Current se PWM_pstOn estiver setado
;verificando PWM_pstOn
	ldr	r0, =PWM_pstOn;
	ldrh	r1, [r0];
	cmp	r1, #0x01;
	bne	ssend;

;atualizando Msk_PWM_Current
	ldr	r0, =Msk_PWM_Current;
	ldr	r2, =PWM_Current;
	ldrh	r1, [r2];
	strh	r1, [r0];
	
ssend
	pop	{r0 - r2, r14};
	bx	r14;
;____________________________________________________

	end;