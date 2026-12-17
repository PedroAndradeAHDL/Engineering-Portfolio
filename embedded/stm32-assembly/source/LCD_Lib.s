	include	_STM32F103C8_Address.s;
		
	global	LCD_Init;
	global	LCD_Command;
	global	LCD_Data;
		
	global	ExtBits;
	global	setTerminalBits;
	global	enPulse;
		
	extern	Delayms;
	extern	Delay500us;
	
	extern	BitsLSB;
	extern	BitsMSB;

;este arquivo contem as subrotinas associadas ao controle do display LCD
;_________________________________________________________
;lcd rs - PA15
;lcd en - PA12
;lcd 4 - PA8
;lcd 5 - PA6
;lcd 6 - PA5
;lcd 7 - PA11



	area	data_LCD_Init, code, readonly;
		
;_________________________________________________________
LCD_Command	
;recebe o comando em R2

;preservando registros
	push	{r0 - r3, r14};

;desativando o EN e RS, RS para comando = 0
	ldr	r0,  =gpioa_base;
	ldr	r1, [r0, #gpioa_odr];
	ldr	r3, =0x6fff
	and	r1, r3;
	str	r1, [r0, #gpioa_odr];
	
;________________________

;extraindo o conteudo de R2 no vetor BitsLSB
	ldr	r0, =BitsLSB;
	bl	ExtBits;
	
;extraindo o conteudo de R2 no vetor BitsMSB
;deslocando R2 4x para a direita 
	lsr	r2, #4;
	ldr	r0, =BitsMSB;
	bl	ExtBits;
	
;vetores preenchidos
;________________________

;carregando os bits mais significativos no barramento
	ldr	r0, =BitsMSB;
	bl	setTerminalBits;
;4 bits mais significativos carregados
;pulsando enable
	bl	enPulse;
	
;carregando os bits menos significativos no barramento
	ldr	r0, =BitsLSB;
	bl	setTerminalBits;
	
;4 bits menos significativos carregados
;pulsando enable
	bl	enPulse;
	
	pop	{r0 - r3, r14};
	bx	r14;

;_________________________________________________________	
LCD_Init

;preservando registros
	push	{r0 - r3, r14};
	
;definindo os pinos de controle como output push/pull
;sendo estes: PAs -> 5, 6, 8, 11, 12 e 15 
	ldr	r0, =gpioa_base;
	ldr	r1, [r0, #gpioa_crl];
	ldr	r3, =0xf00fffff;
	and	r1, r3;
	orr	r1, #0x01100000;
	str	r1, [r0, #gpioa_crl];

	ldr	r1, [r0, #gpioa_crh];
	ldr	r3, =0x0ff00ff0;
	and	r1, r3;
	ldr	r3, =0x10011001;
	orr	r1, r3;
	str	r1, [r0, #gpioa_crh];
	
;desativando o EN e RS, RS para comando = 0
	ldr	r0,  =gpioa_base;
	ldr	r1, [r0, #gpioa_odr];
	ldr	r3, =0x6fff;
	and	r1, r3;
	str	r1, [r0, #gpioa_odr];
	
;aguardando a inicialização do LCD
	mov	r2, #20;
	bl	Delayms;
	
;________________________
;inicializando LCD com 4 bits
	ldr	r0, =BitsMSB;
	mov	r2, #0x3;
	bl	ExtBits;---salvou os 4 MSB em BitMSB
	bl	setTerminalBits;---setou os 4 MSB no barramento
	bl	enPulse;---pulsa enable
	
	mov	r2, #5;
	bl	Delayms;---espera 5ms
	
	bl	enPulse;---pulsa enable
	bl	Delay500us;---espera 500us
	
	bl	enPulse;---pulsa enable
	
	mov	r2, #0x2;
	
	bl	ExtBits;---salvou os 4 MSB em BitMSB
	bl	setTerminalBits;---setou os 4 MSB no barramento
	bl	enPulse;---pulsa enable
	
;agora o LCD opera em 4 bits

;2 linhas, 4 bits e 5x8
	mov	r2, #0x28;
	bl	LCD_Command;
	
;modo incremental
	mov	r2, #0x06;
	bl	LCD_Command;
	
;display e cursor on, com blink
	mov	r2, #0x0F;
	bl	LCD_Command;
	
;limpar display
	mov	r2, #0x01;
	bl	LCD_Command;
	
;posicionar cursor
	mov	r2, #0x80;
	bl	LCD_Command;
	
	pop	{r0 - r3, r14};
	bx	r14;
;_________________________________________________________

LCD_Data
;envia 1 caractere ao LCD
;recebe o caractere em R2

;preservando os registros
	push	{r0 - r3, r14};
	
;desativando o EN e ativando RS, RS para caractere = 1
	ldr	r0,  =gpioa_base;
	ldr	r1, [r0, #gpioa_odr];
	ldr	r3, =0x6fff
	and	r1, r3;
	orr	r1, #0x8000;
	str	r1, [r0, #gpioa_odr];

;extraindo os bits menos significativos de R2
	ldr	r0, =BitsLSB;
	bl	ExtBits;
	
;extraindo os bits mais significativos de R2
	lsr	r2, #4;
	ldr	r0, =BitsMSB;
	bl	ExtBits;
	
;colocando os bits mais significativos no barramento
	bl	setTerminalBits;
;pulsando enable
	bl	enPulse;
	
;colocando os bits menos significativos no barramento
	ldr	r0, =BitsLSB;
	bl	setTerminalBits;
;pulsando o enable
	bl	enPulse;
	
	pop	{r0 - r3, r14};
	bx	r14;
;_________________________________________________________












;_________________________________________________________
;espaço reservado para subrotinas internas da biblioteca

ExtBits
;armazena no vetor os 8 bits menos significativos de um registro
;recebe em R2 o registro de manipulação
;recebe em R0 o endereço do vetor

;preservando registros
	push	{r0 - r3, r14};
	
	mov	r1, r0;
	add	r1, #4;
ExtBits1
	rrxs	r2;
	bcs	_Add01;
	b	_Add00;
_Add01
	mov	r3, #0x01;
	strb	r3, [r0], #0x01;---armazena no vetor com pos incremento de 1 byte
	
	cmp	r1, r0;
	bne	ExtBits1;
	b	EB_End;
	
_Add00
	mov	r3, #0x00;
	strb	r3, [r0], #0x01;---armazena no vetor com pos incremento de 1 byte
	
	cmp	r1, r0;
	bne	ExtBits1;

EB_End
	pop	{r0 - r3, r14};
	bx	r14;
;_________________________________________________________	

setTerminalBits
;recebe em R0 o endereço do vetor LSB ou MSB

;preservando registros
	push	{r0 - r3, r14};

	ldr	r2, =gpioa_base;

;________________________
pa8set
	ldrb	r1, [r0], #1;--carrega o conteudo com pos incremento
	cmp	r1, #0x01;
	beq	is1pa8;
	
	ldr	r1, [r2, #gpioa_odr];
	ldr	r3, =0xfeff;
	and	r1, r3;
	str	r1, [r2, #gpioa_odr];
	
pa6set
	ldrb	r1, [r0], #1;--carrega o conteudo com pos incremento
	cmp	r1, #0x01;
	beq	is1pa6;
	
	ldr	r1, [r2, #gpioa_odr];
	ldr	r3, =0xffbf;
	and	r1, r3;
	str	r1, [r2, #gpioa_odr];
	
pa5set
	ldrb	r1, [r0], #1;--carrega o conteudo com pos incremento
	cmp	r1, #0x01;
	beq	is1pa5;
	
	ldr	r1, [r2, #gpioa_odr];
	ldr	r3, =0xffdf;
	and	r1, r3;
	str	r1, [r2, #gpioa_odr];
	
pa11set
	ldrb	r1, [r0], #1;--carrega o conteudo com pos incremento
	cmp	r1, #0x01;
	beq	is1pa11;
	
	ldr	r1, [r2, #gpioa_odr];
	ldr	r3, =0xf7ff;
	and	r1, r3;
	str	r1, [r2, #gpioa_odr];
	
STB_End
;todos os bits foram setados no terminal
;restaurando registros e retornando
	pop	{r0 - r3, r14};
	bx	r14;
	
;________________________


;________________________




is1pa8
	ldr	r1, [r2, #gpioa_odr];
	orr	r1, #0x100;	
	str	r1, [r2, #gpioa_odr];
	b	pa6set;
	
is1pa6
	ldr	r1, [r2, #gpioa_odr];
	orr	r1, #0x40;	
	str	r1, [r2, #gpioa_odr];
	b	pa5set;
	
is1pa5
	ldr	r1, [r2, #gpioa_odr];
	orr	r1, #0x20;	
	str	r1, [r2, #gpioa_odr];
	b	pa11set;
	
is1pa11
	ldr	r1, [r2, #gpioa_odr];
	orr	r1, #0x800;	
	str	r1, [r2, #gpioa_odr];
	b	STB_End;
	
;________________________

;_________________________________________________________	

enPulse
;preservando registros
	push	{r0 - r3, r14};

;ligando EN e esperando 5ms
	ldr	r0,  =gpioa_base;
	ldrh	r1, [r0, #gpioa_odr];
	orr	r1, #0x1000;
	strh	r1, [r0, #gpioa_odr];
	bl	Delay500us;
	
;desativando EN
	ldrh	r1, [r0, #gpioa_odr];
	ldr	r3, =0xefff;
	and	r1, r3;
	strh	r1, [r0, #gpioa_odr];
	
;retornando
	pop	{r0 - r3, r14};
	bx	r14;
	
;_________________________________________________________	

	end;