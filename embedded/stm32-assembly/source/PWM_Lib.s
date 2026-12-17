	include	_STM32F103C8_Address.s;
		
	global	PWM_Init;
	global	PWM_Update;
	global	RPM_Max_Meas;
		
	extern	PWM_pstOn;
	extern	RPM_Ctrl;
	extern	Rev_Cnt;
	extern	PWM_Current;
	extern	Msk_RPM_Goal;
	extern	Msk_PWM_Pass;
	extern	Msk_PWM_Current;
	extern	Stk_PWM_Flag;
	extern	RPM_Max;
	extern	RPM_Current;
		
	extern	Delayms;

;______________________________________________________________________________________________________

	area	PWM_Lib_Code, code, readonly;



PWM_Init
;rotina de inicialização do PWM

;preservando registros
	push	{r0 - r3, r14};

;configurando PB6 para saida pushpull alternate
	ldr	r0, =gpiob_base;
	ldr	r1, [r0, #gpiob_crl];
	and	r1, #0xf0ffffff;
	orr	r1, #0x09000000;
	str	r1, [r0, #gpiob_crl];
	
;configurando ARR 
	ldr	r0, =tim4_base;
	mov	r1, #1000;
	strh	r1, [r0, #tim4_arr];
	
;configurando PSC para frequencia de 80Hz
	mov	r1, #99;
	str	r1, [r0, #tim4_psc];
	
;configurando CCR1 para 15%
;	mov	r1, #30;
;	strh	r1, [r0, #tim4_ccr1];

;configurando CCMR1 para PWM1 mode
	ldrh	r1, [r0, #tim4_ccmr1];
	ldr	r3, =0x60;
	orr	r1, r3;
	strh	r1, [r0, #tim4_ccmr1];
	
;configurando CCER
	ldrh	r1, [r0, #tim4_ccer];
	orr	r1, #0x01;
	strh	r1, [r0, #tim4_ccer];

;ligando timer
	ldrh	r1, [r0, #tim2_cr1];
	orr	r1, #0x01;
	strh	r1, [r0, #tim2_cr1];

;configuraçoes completas
	pop	{r0 - r3, r14};
	bx	r14;
;______________________________________________________________________________________________________

PWM_Update
;rotina de atualização de PWM

;preservando registros
	push	{r0 - r4, r14};

;verificando flag do STK
	ldr	r0, =Stk_PWM_Flag;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	pwmuend;

;se estiver setado, zera a flag
	mov	r1, #0x00;
	strb	r1, [r0];
	
;verificando controle do RPM
	ldr	r0, =RPM_Ctrl;
	ldrh	r1, [r0];
	cmp	r1, #0x00;
	bne	pwmuend;
	
;verificando flag do pre set
	ldr	r0, =PWM_pstOn;
	ldrh	r1, [r0];
	cmp	r1, #0x01;
	beq	pwmuend;
	
;stk autorizado, controle do RPM de acordo e pre set desativado, prossegue
;carregando variaveis
	ldr	r0, =Msk_RPM_Goal;
	ldrh	r1, [r0];
	ldr	r2, =RPM_Current;
	ldrh	r3, [r2];
	
	cmp	r3, r1;
	bmi	pwminc;
	
;verificando se é necessário decrementar
	add	r4, r1, #100;
	cmp	r4, r3;---compara o desejado com atual + 50, se for positivo nao decrementar
	bpl	pwmuend1
	
;decrementa PWM com base no passo de mudança
	ldr	r0, =Msk_PWM_Pass;
	ldrh	r1, [r0];
	ldr	r2, =Msk_PWM_Current;
	ldrh	r3, [r2];
	sub	r3, r1;
	strh	r3, [r2];
	b	pwmuend;
	
pwminc

;verificando se é necessário incrementar
	sub	r4, r1, #100;
	cmp	r4, r3;---compara o desejado com atual + 50, se for negativo nao incrementa
	bmi	pwmuend1

;incrementa PWM com base no passo de mudança
	ldr	r0, =Msk_PWM_Pass;
	ldrh	r1, [r0];
	ldr	r2, =Msk_PWM_Current;
	ldrh	r3, [r2];
	add	r1, r3;
	cmp	r1, #100;
	bhi	pwmuend;---se for maior que 100, nao atualiza
	
	strh	r1, [r2];
pwmuend
;atualizando CCR1
	ldr	r2, =Msk_PWM_Current;
	ldrh	r1, [r2];
	ldr	r0, =tim4_base;
	mov	r2, #5;---ajustando a escala do capture compare
	mul	r1, r2;
	str	r1, [r0, #tim4_ccr1];---PWM atualizado
pwmuend1
	pop	{r0 - r4, r14};
	bx	r14;


;______________________________________________________________________________________________________

RPM_Max_Meas
;rotina de medida de RPM maximo

;preservando registros
	push	{r0 - r2, r14};

;setando PWM em 100%
	ldr	r0, =tim4_base;
	mov	r1, #1000;
	str	r1, [r0, #tim4_ccr1];
	
;esperando 4 segundos
	mov	r2, #50000;
	bl	Delayms;
	
;calculando RPM maximo
	ldr	r0, =Rev_Cnt;
	ldrh	r1, [r0];
	mov	r2, #2;
	mul	r1, r2;
	ldr	r0, =RPM_Max;
	strh	r1, [r0];---salvando
	
;resetando Rev_Cnt;
	ldr	r0, =Rev_Cnt;
	mov	r1, #0x00;
	strh	r1, [r0];
	
;resetando o PWM
	ldr	r0, =tim4_base;
	mov	r1, #100;
	str	r1, [r0, #tim4_ccr1];
	
	pop	{r0 - r2, r14};
	bx	r14;

;______________________________________________________________________________________________________

	end