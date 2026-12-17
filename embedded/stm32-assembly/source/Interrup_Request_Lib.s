	include	_STM32F103C8_Address.s;
	
	global	InterrupRequest_Init
	global	RevCountIrq;
	
	extern	Rev_Cnt;

;_________________________________________________________


	area	Interrupt_Request_Lib_Code, code, readonly;
		
InterrupRequest_Init

;preservando registros
	push	{r0, r1, r14};

;configurando PB7 como input pulldown
	ldr	r0, =gpiob_base;
	ldr	r1, [r0, #gpiob_crl];
	movw	r2, #0xffff;
	movt	r2, #0x0fff;
	and	r1, r2;
	orr	r1, #0x80000000;
	str	r1, [r0, #gpiob_crl];

;habilitando clock de gpiob e afio
	ldr	r0, =rcc_base;
	ldr	r1, [r0, #rcc_apb2enr];
	orr	r1, #0x09;
	str	r1, [r0, #rcc_apb2enr];
	
;habilitando a requisição de interrupção de EXTI9_5 em NVIC
	ldr	r0, =nvic_base;
	ldr	r1, [r0, #nvic_iser0];
	movw	r2, #0x00;
	movt	r2, #0x80;
	orr	r1, r2;
	str	r1, [r0, #nvic_iser0];

;habilitando a interrupção de PB7 em AFIO
	ldr	r0, =afio_base;
	ldr	r1, [r0, #afio_exticr2];
	orr	r1, #0x1000;
	str	r1, [r0, #afio_exticr2];
	
;desmascarando a interrupção em EXTI
	ldr	r0, =exti_base;
	ldr	r1, [r0, #exti_imr];
	orr	r1, #0x80;
	str	r1, [r0, #exti_imr];
	
;configurando a interrupção do tipo borda de subida
	ldr	r1, [r0, #exti_rtsr];
	orr	r1, #0x80;
	str	r1, [r0, #exti_rtsr];

;configurações de interrupção em PB7 do tipo rising trigger, concluidas

	pop	{r0, r1, r14};
	bx	r14;

;_________________________________________________________

RevCountIrq
;rotina de interrupção de contagem de revolução do fan

;se realmente tiver 1 no pino, incrementa
	ldr	r0, =Rev_Cnt;
	ldrh	r1, [r0];
	add	r1, #0x01;
	strh	r1, [r0];
	
;limpando flag de interrupção
rciend
	ldr	r0, =exti_base;
	ldr	r1, [r0, #exti_pr];
	orr	r1, #0x80;
	str	r1, [r0, #exti_pr];

	bx	r14;

;_________________________________________________________

	end;
