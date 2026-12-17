	include	_STM32F103C8_Address.s;
	
	global	BCD_Convert;
	global	ASCII_Convert;


;_____________________________________________________________________

	
	area	BCD_Convert_Code, code, readonly;


	
BCD_Convert
;declarando subrotina de conversao BCD
;recebe o endereço da variavel em r0
;recebe o endereço da variavel de saida em r1
;converte em um numero de 4 casas decimais

;preservando registros
	push	{r0 - r6, r14};

;carregando o valor da variavel
	ldrh	r2, [r0];

;valores de controle
	mov	r3, #1000;
	mov	r4, #0x00;
	mov	r5, #4;
	mov	r6, #10;
pk0bc
	subs	r2, r3;
	bmi	pk1bc;

;se nao for negativo, incrementa r5
	add	r4, #0x01;
	b	pk0bc;

pk1bc
;preparando para converter o proximo algarismo
	add	r2, r3;
	udiv	r3, r6;
	lsl	r4, #4;
	subs	r5, #0x01;
	bne	pk0bc;
	lsr	r4, #4;
	
;se passou desse ponto, a conversão terminou
;salvando no vetor de saida
	strh	r4, [r1];
	
;retornando
	pop	{r0 - r6, r14};
	bx	r14;
	
;_____________________________________________________________________

;subrotina converte um numero em seu equivalente ASCII
ASCII_Convert
;recebe em r2 o numero
;retorna em r2 o hexadecimal ASCII equivalente

;preservando registros
	push	{r14};
	
;descobrindo o numero
	cmp	r2, #0x00;
	beq	CaseN0;
	
	cmp	r2, #0x01;
	beq	CaseN1;
	
	cmp	r2, #0x02;
	beq	CaseN2;
	
	cmp	r2, #0x03;
	beq	CaseN3;
	
	cmp	r2, #0x04;
	beq	CaseN4;
	
	cmp	r2, #0x05;
	beq	CaseN5;
	
	cmp	r2, #0x06;
	beq	CaseN6;
	
	cmp	r2, #0x07;
	beq	CaseN7;
	
	cmp	r2, #0x08;
	beq	CaseN8;
	
	cmp	r2, #0x09;
	beq	CaseN9;
	
CaseN0
	mov	r2, #n0;
	b	acend;
CaseN1
	mov	r2, #n1;
	b	acend;
CaseN2
	mov	r2, #n2;
	b	acend;
CaseN3
	mov	r2, #n3;
	b	acend;
CaseN4
	mov	r2, #n4;
	b	acend;
CaseN5
	mov	r2, #n5;
	b	acend;
CaseN6
	mov	r2, #n6;
	b	acend;
CaseN7
	mov	r2, #n7;
	b	acend;
CaseN8
	mov	r2, #n8;
	b	acend;
CaseN9
	mov	r2, #n9;
	b	acend;

acend
	pop	{r14};
	bx	r14;


;_____________________________________________________________________


	end;