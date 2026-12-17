	include	_STM32F103C8_Address.s;
		
	global	CLKs_Enables;
		
;este arquivo habilita os clocks de: TIM2, GPIOA, GPIOB e GPIOC
;_________________________________________________________


	area	data_CLKs_Enables, code, readonly;


CLKs_Enables

;preservando os registros
	push	{r0, r1, r14};
	
;habilitando o clock de TIM2 e TIM4
	ldr	r0, =rcc_base;
	mov	r1, #0x05;
	str	r1, [r0, #rcc_apb1enr];
	
; Habilitando os clocks de GPIOA, GPIOB, GPIOC e AFIO e ADC1
	ldr	r1, [r0, #rcc_apb2enr];
	orr	r1, r1, #0x21C;  ; GPIOA, GPIOB, GPIOC
	orr	r1, r1, #0x01;  ; AFIO
	str	r1, [r0, #rcc_apb2enr];
	
; Desabilitando JTAG e habilitando apenas SWD
	ldr	r0, =afio_base;
	ldr	r1, [r0, #afio_mapr];
	bic	r1, r1, #(7 << 24);  ; Limpa os bits de configuração JTAG/SWD
	orr	r1, r1, #(2 << 24);  ; Habilita apenas SWD, desabilita JTAG
	orr	r1, r1, #0x02;---remapeando i2c
	str	r1, [r0, #afio_mapr];
	
;retornando da suborotina
	pop	{r0, r1, r14};
	bx	r14;
	
;_________________________________________________________
	
	end;