	include	_STM32F103C8_Address.s;
		
	global	ADC_OnOffRead;
	global	ADC_Init;
		
	extern	RPM_Ctrl;
	
	extern	ADC_On;
		
	extern	Msk_PWM_Current;
		
	extern	UpdateFlag;
	extern	Stk_Adc_Flag;
	
	
;__________________________________________________________________________________________________________________



	area	ADC_Lib_Code, code, readonly;
		
		
ADC_Init
;codigo de inicialização do ADC

;preservando registros
	push	{r0 - r2, r14};
	
;configurando o clock do ADC1 para 2MHz
	ldr	r0, =rcc_base;
	ldr	r1, [r0, #rcc_cfgr];
	orr	r1, #0x4000;
	str	r1, [r0, #rcc_cfgr];
	
;definindo PB1 como input analog
	ldr	r0, =gpiob_base;
	ldr	r1, [r0, #gpiob_crl];
	and	r1, #0xffffff0f;
	str	r1, [r0, #gpiob_crl];
	
;definindo o canal 9
	ldr	r0, =adc1_base;
	ldr	r1, [r0, #adc1_sqr3];
	mov	r2, #0x9;
	orr	r1, r2;
	str	r1, [r0, #adc1_sqr3];	
	
;configura  es concluidas
	pop	{r0 - r2, r14};
	bx	r14;
	
;__________________________________________________________________________________________________________________

ADC_OnOffRead
;subrotina de registro de conversão AD

;preservando registros
	push	{r0 - r2, r14};

;verificando se o ADC deve ligar 
	ldr	r0, =RPM_Ctrl;
	ldrh	r1, [r0];
	cmp	r1, #0x01;
	bne	adcor1;---se nao for solicitado, verifica se o ADC esta ligado
	
;se for solicitado, atualiza flag e liga o ADC
	ldr	r0, =ADC_On;
	mov	r1, #0x01;
	strb	r1, [r0];

;iniciando o ADC1 e aguardando tempo de inicializaçao;
	ldr	r0, =adc1_base;
	ldr	r1, [r0, #adc1_cr2];
	orr	r1, #0x1;
	str	r1, [r0, #adc1_cr2];
	nop;
	nop;
	nop;
	nop;
	nop;
	nop;
	nop;
	
;garantindo a inicializaçao
	ldr	r1, [r0, #adc1_cr2];
	orr	r1, #0x1;
	str	r1, [r0, #adc1_cr2]
	
;lendo conversao
	ldrh	r1, [r0, #adc1_dr];
	
;convertendo na escala 0 - 500
	mov	r0, #40;
	udiv	r1, r0;
;atualizando PWM
	ldr	r0, =Msk_PWM_Current;
	strh	r1, [r0];

;verificando flag que autoriza o update na flag
	ldr	r0, =Stk_Adc_Flag;
	ldrb	r2, [r0];
	cmp	r2, #0x01;
	bne	adcorend;

;zerando flag
	mov	r2, #0x00;
	strb	r2, [r0];
	
;atualizando flag de atualização de variavel
	ldr	r0, =UpdateFlag;
	mov	r1, #0x01;
	strb	r1, [r0];

	b	adcorend;
	
adcor1
;verificando se o ADC esta ligado 
	ldr	r0, =ADC_On;
	ldrb	r1, [r0];
	cmp	r1, #0x01;
	bne	adcorend;---se estiver ligado, desliga
	
;atualizando flag
	mov	r1, #0x00;
	strb	r1, [r0];
;desligando ADC
	ldr	r0, =adc1_base;
	ldr	r1, [r0, #adc1_cr2];
	movw	r2, #0xffff;
	movt	r2, #0xfffe;
	and	r1, r2;
	str	r1, [r0, #adc1_cr2];
	ldr	r0, =Stk_Adc_Flag;
	mov	r1, #0x01;
	strb	r1, [r0];
	
adcorend

	pop	{r0 - r2, r14};
	bx	r14;
	
;__________________________________________________________________________________________________________________


	end;