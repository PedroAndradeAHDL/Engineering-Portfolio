	include	_STM32F103C8_Address.s;
		
	export	SysTickInterrupRequest;
		
	global	SysTick_Init;
	global	SysTickUpdate;
		
	extern	StkUpdateRqst;
	extern	Msk_Process_Time;
	extern	Stk_Reload;
	extern	Stk_Adc_Flag;
	extern	RPM_Current;
	extern	Stk_PWM_Flag;
	extern	Rev_Cnt;
		
		
;__________________________________________________________________________________________


	area	SysTick_Code, code, readonly;
		
		
SysTick_Init

;preservando registros
	push	{r0, r1, r14};

;rotina de inicialização do systick timer
;carregando systick para 1s
	ldr	r0, =stk_base;
	movw	r1, #0x4240;
	movt	r1, #0xf;
	str	r1, [r0, #stk_load];
	
;habilitando systick e interrupção
	ldr	r1, [r0, #stk_ctrl];
	orr	r1, #0x03;
	str	r1, [r0, #stk_ctrl];
	
	pop	{r0, r1, r14};
	bx	r14;

;__________________________________________________________________________________________

SysTickUpdate

;preservando registros
	push	{r0 - r2, r14};

;rotina de atualização do stk_load
;verificando requisição de atualização
	ldr	r0, =StkUpdateRqst;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	stuend;
	
;zera flag de requisição
	mov	r1, #0x00;
	strb	r1, [r0];

;se requisitado, atualiza com base em Msk_Process_Time
	ldr	r0, =Msk_Process_Time;
	ldrh	r1, [r0];
	movw	r2, #0x4240;
	movt	r2, #0xf;
	mul	r1, r2;
	
;atualizando registro
	ldr	r0, =stk_base;
	str	r1, [r0, #stk_load];
	
stuend
	pop	{r0 - r2, r14};
	bx	r14;

;__________________________________________________________________________________________

SysTickInterrupRequest
;rotina de interrupção do systick timer
;sinaliza algumas flags de controle de tempo
;calcula e atualiza o valor atual do RPM
	ldr	r0, =Stk_Reload;
	mov	r1, #0x01;
	strb	r1, [r0];
	ldr	r0, =Stk_Adc_Flag;
	strb	r1, [r0];
	ldr	r0, =Stk_PWM_Flag;
	strb	r1, [r0];
	
;calculando RPM
	ldr	r0, =Rev_Cnt;
	ldrh	r1, [r0];
	ldr	r2, =Msk_Process_Time;
	ldrh	r3, [r2];
	mov	r2, #120;
	mul	r3, r2;
	mov	r2, #60;
	cmp	r1, r3;
	bmi	sirend;
	
	sub	r1, r3;---reduzindo erro
	mul	r1, r2;
sirend	
	udiv	r1, r1, r3;
	mov	r3, #4;---reduzindo erro
	udiv	r1, r1, r3;
	mov	r3, #75;
	mul	r1, r3;
	ldr	r0, =RPM_Current;---atualizando valor
	strh	r1, [r0];

;zerando a contagem
	ldr	r0, =Rev_Cnt;
	mov	r1, #0x00;
	strh	r1, [r0];
	
	bx	r14;

;__________________________________________________________________________________________


	end;