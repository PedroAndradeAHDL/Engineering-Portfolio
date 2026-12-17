	include	_STM32F103C8_Address.s;
	
	global	Delayms;
	global	Delay500us;
	
		
;este arquivo contem uma subrotina de espera dada em ms pelo valor passado 
;em R2
;tambem contem uma subrotina de espera predefinida em 40us	
;_________________________________________________________


	area	prog_Delayms, code, readonly;
		
Delayms
	
;preservando registros
	push	{r0 - r2, r14};
	
;configurando PSC para 1ms de ciclo
	ldr	r0, =tim2_base;
	mov	r1, #7999;
	str	r1, [r0, #tim2_psc];
	
;configurações concluidas
;_________________________________________________________
;subrotina de controle de espera com tempo de 1ms
;recebe parametro por R2 com o tempo em ms a ser esperado

;configurando o ARR com o parametro em R2
	str	r2, [r0, #tim2_arr];

;iniciando o timer
	ldr	r1, [r0, #tim2_cr1];
	orr	r1, #0x01;
	str	r1, [r0, #tim2_cr1];
	
;recenseamento
pkmn0
	ldr	r1, [r0, #tim2_sr];
	ands	r1, #0x01;
	beq	pkmn0;
	
;zerando flag
	mov	r1, #0x0;
	str	r1, [r0, #tim2_sr];
	
;desativando o timer
	ldr	r1, [r0, #tim2_cr1];
	and	r1, #0xfffffffe;
	str	r1, [r0, #tim2_cr1];
	
	pop	{r0 - r2, r14};
	bx	r14;

;_________________________________________________________

Delay500us

;preservando registros
	push	{r0 - r2, r14};
	
;configurando PSC para 1ms de ciclo
	ldr	r0, =tim2_base;
	mov	r1, #799;
	str	r1, [r0, #tim2_psc];
	mov	r2, #0x05;
	
;configurações concluidas
;_________________________________________________________
;subrotina de controle de espera com tempo de 1ms
;recebe parametro por R2 com o tempo em ms a ser esperado

;configurando o ARR com o parametro em R2
	str	r2, [r0, #tim2_arr];

;iniciando o timer
	ldr	r1, [r0, #tim2_cr1];
	orr	r1, #0x01;
	str	r1, [r0, #tim2_cr1];
	
;recenseamento
pk0d5
	ldr	r1, [r0, #tim2_sr];
	ands	r1, #0x01;
	beq	pk0d5;
	
;zerando flag
	mov	r1, #0x0;
	str	r1, [r0, #tim2_sr];
	
;desativando o timer
	ldr	r1, [r0, #tim2_cr1];
	and	r1, #0xfffffffe;
	str	r1, [r0, #tim2_cr1];
	
	pop	{r0 - r2, r14};
	bx	r14;	
;_________________________________________________________

	end;