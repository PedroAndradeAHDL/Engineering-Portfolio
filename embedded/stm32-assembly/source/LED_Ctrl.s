	include	_STM32F103C8_Address.s;
		
	global	LED_Ctrl_Init;
	global	LEDs_Ctrl_Update;
		
	extern	Msk_PWM_Current;
		
;____________________________________________________________________________________________
;este arquivo trata a atualização da fila de LEDs da placa com base no
;valor atual do PWM aplicado
;existem 8 LEDs, cada LED aceso indica um incremento de 12,5% 
;no sinal do PWM

	area	LED_Ctrl_Code, code, readonly;


LED_Ctrl_Init
;rotina de inicialização dos LEDs

;preservando registros
	push	{r0 - r2, r14};

;definindo PAs: 0, 1, 2, 5, 6, 8, 11 e 15 como output pushpull
	ldr	r0, =gpioa_base;
	ldr	r1, [r0, #gpioa_crl];
	movw	r2, #0xf000;
	movt	r2, #0xf00f;
	and	r1, r2;
	movw	r2, #0x0111;
	movt	r2, #0x0110;
	orr	r1, r2;
	str	r1, [r0, #gpioa_crl];
	
	ldr	r1, [r0, #gpioa_crh];
	movw	r2, #0x0ff0;
	movt	r2, #0x0fff;
	and	r1, r2;
	movw	r2, #0x1001;
	movt	r2, #0x1000;
	orr	r1, r2;
	str	r1, [r0, #gpioa_crh];
	
;apagando todos os LEDs
	ldr	r1, [r0, #gpioa_odr];
	movw	r2, #0x7698;
	and	r1, r2;
	str	r1, [r0, #gpioa_odr];
	
	pop	{r0 - r2, r14};
	bx	r14;
	
;_______________________________________________________________________________________

LEDs_Ctrl_Update
;definindo a subrotina que atualiza os LEDs de acordo com o valor do PWM

;preservando registros
	push	{r0 - r4, r14};

;carregando a variavel
	ldr	r0, =Msk_PWM_Current;
	ldrh	r1, [r0];
	ldr	r2, =gpioa_base;
	ldr	r3, [r2, #gpioa_odr];
	movw	r4, #0x7698;
	movt	r4, #0xffff;
	
;fazendo os condicionais
	cmp	r1, #12;
	bmi	ledon0;
	
	cmp	r1, #24;
	bmi	ledon1;
	
	cmp	r1, #36;
	bmi	ledon2;
	
	cmp	r1, #48;
	bmi	ledon3;
	
	cmp	r1, #60;
	bmi	ledon4;
	
	cmp	r1, #72;
	bmi	ledon5;
	
	cmp	r1, #84;
	bmi	ledon6;
	
	cmp	r1, #96;
	bmi	ledon7;
	
	cmp	r1, #101;
	bmi	ledon8;
	
ledon0
	and	r3, r4;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon1
	movw	r1, #0x01;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon2
	movw	r1, #0x03;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon3
	movw	r1, #0x07;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon4
	movw	r1, #0x8007;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon5
	movw	r1, #0x8107;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon6
	movw	r1, #0x8147;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon7
	movw	r1, #0x8167;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
	b	lcuend;
ledon8
	movw	r1, #0x8967;
	and	r3, r4;
	orr	r3, r1;
	str	r3, [r2, #gpioa_odr];
lcuend
	pop	{r0 - r4, r14};
	bx	r14;
	
;_______________________________________________________________________________________

	end;
	
	
	
	
	