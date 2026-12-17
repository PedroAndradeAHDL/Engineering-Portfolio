	include	_STM32F103C8_Address.s;
	
	global	LCD_InitNew;
	global	LCD_Clear;
	global	LCD_InitNew;
	global	LCD_Data_New;
				
	extern	LCD_Command;
	extern	LCD_Data;
	extern	ExtBits;
	extern	setTerminalBits;
	extern	enPulse;
		
	extern	Delayms;
	extern	Delay500us;
		
	extern	BitsLSB;
	extern	BitsMSB;
		
	extern	Vt_ASCII;
	extern	Index;
	extern	Cnt;
	extern	ConstCommand;
	extern	Position;	
	
;________________________________________________________


	area	LCD_Invert_Lib_Code, code, readonly;
		
List_Init
;inicializa a lista

;preservando registros
	push	{r0 - r2, r14};


;inicializa a lista zerando os componentes

	ldr	r0, =Vt_ASCII;
	mov	r1, r0;
	add	r1, #16;
	mov	r2, #0x00;

pk0li
	strh	r2, [r0], #0x02;
	cmp	r1, r0;
	bne	pk0li;
	
;zera index
	ldr	r0, =Index;
	strb	r2, [r0];
	
	pop	{r0 - r2, r14};
	bx	r14;

;________________________________________________________


List_Add
;adiciona na lista
;recebe em r2 o caractere a ser adicionado

;preservando registros
	push	{r0 - r5, r14};

;carregando o valor de index
	ldr	r1, =Index;
	ldrb	r3, [r1];
	mov	r4, r3;
	mov	r5, #0x02;
	mul	r4, r5;

;salvando o ASCII no vetor
	ldr	r0, =Vt_ASCII;
	strb	r2, [r0, r4];
	
;salvando o respectivo index
	add	r4, #0x01;
	strb	r3, [r0, r4];
	
	pop	{r0 - r5, r14};
	bx	r14;
	
;________________________________________________________

	
List_Exist
;função de verificaçãom d existencia em lista
;recebe parametro em r2 -> ASCII a ser procurado
;retorna em r2 -> boleano 0 ou 1 para existencia na lista

;preservando registros
	push	{r0, r1, r3, r14};

	ldr	r0, =Vt_ASCII;
	mov	r3, r0;
	add	r3, #0x10;
	
;buscando elemento
pk0le
	ldrb	r1, [r0], #0x02;
	cmp	r3, r0;
	
	beq	endle0;
	
	cmp	r1, r2;
	
	bne	pk0le;
	
	mov	r2, #0x01;
	
	b	endle;
	
endle0
	mov	r2, #0x00;
	
endle
	pop	{r0, r1, r3, r14};
	bx	r14;
	
;________________________________________________________


List_Search_Index
;função de verificaçãom d existencia em lista
;recebe parametro em r2 -> ASCII a ser procurado
;retorna em r2 -> index relativo
;ESTA FUNÇÃO SO PODE SER USADA SE HOUVER CERTEZA DA EXISTEM DO ITEM NA LISTA!!!

;preservando registros
	push	{r0, r1, r3, r14};

	ldr	r0, =Vt_ASCII;
	
;buscando elemento
pk0lsi
	ldrb	r1, [r0], #0x02;

	cmp	r1, r2;
	
	bne	pk0lsi;
	
;carregando o index 
	ldrb	r2, [r0, #-0x01]!;
	
	pop	{r0, r1, r3, r14};
	bx	r14;

;________________________________________________________

	
LCD_InitNew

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
	
;modo decremental
	mov	r2, #0x04;
	bl	LCD_Command;
	
;0x0f: display e cursor on, com blink, 0x0c: cursor off, com blink off
	mov	r2, #0x0c;
	bl	LCD_Command;
	
;limpar display
	mov	r2, #0x01;
	bl	LCD_Command;
	
;reinicializa as variaveis de controle 
	bl	LCD_Clear;
	
	pop	{r0 - r3, r14};
	bx	r14;

;________________________________________________________


InternalLcdDataSwitch
;subrotina de registro de bitmap personalizado
;recebe o endereço do vetor bitmap associado em r2

;preservando registros
	push	{r0 - r3, r14};

;manipulando vetor de bitmap
	mov	r1, r2;---r1 contem o endereço do vetor
	add	r1, #0x07;
	mov	r3, r1;
	sub	r3, #0x08;---registro de controle

;chamando comando de registro de bitmap
	ldr	r0, =ConstCommand;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
;loop de registro
pkilds
	ldrb	r2, [r1], #-0x01;
	bl	LCD_Data;
	
	cmp	r1, r3;
	bne	pkilds;
	
;setando posição para impressao do caractere
	ldr	r0, =Position;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
;atualizando position
	sub	r2, #0x01;
	strb	r2, [r0];
	
;imprimindo o novo caractere
	ldr	r0, =Index;
	ldrb	r2, [r0];
	bl	LCD_Data;
	
;retornando
	pop	{r0 - r3, r14};
	bx	r14;
	
;________________________________________________________

	
LCD_Clear
;limpa o lcd e deixa pronto para uso, reinicializa tudo, LCd e lista

;preservando registros
	push	{r0 - r2, r14};

;reinicializa as variaveis de controle 

;Cnt = 16
	ldr	r0, =Cnt;
	mov	r1, #0x10;
	strb	r1, [r0];
	
;Index = 0
	ldr	r0, =Index;
	mov	r1, #0x00;
	strb	r1, [r0];
	
;ConstCommand = 0x48 -> base do vetor de dados personalizado
	ldr	r0, =ConstCommand;
	mov	r1, #0x40;
	strb	r1, [r0];
	
;Position = 0xcf
	ldr	r0, =Position;
	mov	r1, #0xcf;
	strb	r1, [r0]; 
	
;setando cursor na posição inicial
	mov	r2, #0xcf;
	bl	LCD_Command;
	
;limpa a lista
	bl	List_Init;
	
;retornando 
	pop	{r0 - r2, r14};
	bx	r14;
	
;________________________________________________________


	LTORG;

;________________________________________________________


LCD_DataSwitch
;definindo funçao de identificação de caractere
; recebe em r2 o caractere

;preservando registros
	push	{r2, r14};

case_A
	cmp	r2, #A;
	bne	case_B;
	
	ldr	r2, =vet_A;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;

case_B
	cmp	r2, #BB;
	bne	case_C;
	
	ldr	r2, =vet_B;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_C
	cmp	r2, #C;
	bne	case_D;
	
	ldr	r2, =vet_C;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_D
	cmp	r2, #D;
	bne	case_E;
	
	ldr	r2, =vet_D;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_E
	cmp	r2, #E;
	bne	case_F;
	
	ldr	r2, =vet_E;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_F
	cmp	r2, #F;
	bne	case_G;
	
	ldr	r2, =vet_F;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_G
	cmp	r2, #G;
	bne	case_J;
	
	ldr	r2, =vet_G;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_J
	cmp	r2, #J;
	bne	case_K;
	
	ldr	r2, =vet_J;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_K	
	cmp	r2, #K;
	bne	case_L;
	
	ldr	r2, =vet_K;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_L
	cmp	r2, #L;
	bne	case_P;
	
	ldr	r2, =vet_L;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_P
	cmp	r2, #P;
	bne	case_Q;
	
	ldr	r2, =vet_P;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_Q
	cmp	r2, #Q;
	bne	case_R;
	
	ldr	r2, =vet_Q;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_R
	cmp	r2, #R;
	bne	case_T;
	
	ldr	r2, =vet_R;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_T
	cmp	r2, #T;
	bne	case_U;
	
	ldr	r2, =vet_T;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_U
	cmp	r2, #U;
	bne	case_V;
	
	ldr	r2, =vet_U;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_V
	cmp	r2, #V;
	bne	case_W;
	
	ldr	r2, =vet_V;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_W
	cmp	r2, #W;
	bne	case_Y;
	
	ldr	r2, =vet_W;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_Y
	cmp	r2, #Y;
	bne	case_Z;
	
	ldr	r2, =vet_Y;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_Z
	cmp	r2, #Z;
	bne	case_a;
	
	ldr	r2, =vet_Z;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;


case_a
	cmp	r2, #a;
	bne	case_b;
	
	ldr	r2, =vet_a;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_b
	cmp	r2, #bb;
	bne	case_c;
	
	ldr	r2, =vet_b;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_c
	cmp	r2, #c;
	bne	case_d;
	
	ldr	r2, =vet_c;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_d
	cmp	r2, #d;
	bne	case_e;
	
	ldr	r2, =vet_d;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_e
	cmp	r2, #e;
	bne	case_f;
	
	ldr	r2, =vet_e;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_f
	cmp	r2, #f;
	bne	case_g;
	
	ldr	r2, =vet_f;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_g
	cmp	r2, #g;
	bne	case_h;
	
	ldr	r2, =vet_g;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_h
	cmp	r2, #h;
	bne	case_i;
	
	ldr	r2, =vet_h;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_i
	cmp	r2, #i;
	bne	case_j;
	
	ldr	r2, =vet_i;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_j
	cmp	r2, #j;
	bne	case_k;
	
	ldr	r2, =vet_j;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_k
	cmp	r2, #k;
	bne	case_n;

	ldr	r2, =vet_k;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_n
	cmp	r2, #n;
	bne	case_m;
	
	ldr	r2, =vet_n;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_m
	cmp	r2, #m;
	bne	case_o;
	
	ldr	r2, =vet_m;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_o
	cmp	r2, #o;
	bne	case_p;
	
	ldr	r2, =vet_o;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_p
	cmp	r2, #p;
	bne	case_r;
	
	ldr	r2, =vet_p;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_r
	cmp	r2, #r;
	bne	case_s;
	
	ldr	r2, =vet_r;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_s
	cmp	r2, #s;
	bne	case_t;
	
	ldr	r2, =vet_s;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_t
	cmp	r2, #t;
	bne	case_u;
	
	ldr	r2, =vet_t;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_u
	cmp	r2, #u;
	bne	case_v;
	
	ldr	r2, =vet_u;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_v
	cmp	r2, #v;
	bne	case_y;
	
	ldr	r2, =vet_v;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_y
	cmp	r2, #y;
	bne	case_z;
	
	ldr	r2, =vet_y;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_z
	cmp	r2, #z;
	bne	case_excla;
	
	ldr	r2, =vet_z;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;


case_excla
	cmp	r2, #excla;
	bne	case_ecomer;
	
	ldr	r2, =vet_excla;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_ecomer
	cmp	r2, #ecomer;
	bne	case_virgula;
	
	ldr	r2, =vet_ecomer;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_virgula
	cmp	r2, #virgula;
	bne	case_ponto;
	
	ldr	r2, =vet_virgula;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_ponto
	cmp	r2, #ponto;
	bne	case_pontvirg;
	
	ldr	r2, =vet_ponto;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_pontvirg
	cmp	r2, #pontvirg;
	bne	case_interro;
	
	ldr	r2, =vet_pontvirg;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_interro
	cmp	r2, #interro;
	bne	case_potencia;
	
	ldr	r2, =vet_interro;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_potencia
	cmp	r2, #potencia;
	bne	case_under;
	
	ldr	r2, =vet_potencia;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_under
	cmp	r2, #under;
	bne	case_um;
	
	ldr	r2, =vet_under;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;

case_um
	cmp	r2, #n1;
	bne	case_dois;
	
	ldr	r2, =vet_um;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_dois
	cmp	r2, #n2;
	bne	case_tres;
	
	ldr	r2, =vet_dois;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_tres
	cmp	r2, #n3;
	bne	case_quatro;
	
	ldr	r2, =vet_tres;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_quatro
	cmp	r2, #n4;
	bne	case_cinco;
	
	ldr	r2, =vet_quatro;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_cinco
	cmp	r2, #n5;
	bne	case_sete;
	
	ldr	r2, =vet_cinco;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;
case_sete
	cmp	r2, #n7;
	bne	ldwend;
	
	ldr	r2, =vet_sete;
	bl	InternalLcdDataSwitch;
	
	b	ldwend;


ldwend
;retornando
	pop	{r2, r14};
	bx	r14;
;________________________________________________________


	LTORG;

;________________________________________________________

	
LCD_Reuse_Char
;função de reciclagem de caracteres nativos do LCD 
;recebe caracetere em r2
;retorn 1 em r2 para correspondencia
;retorna 0 em r2 em caso de nao correspondencia

;preservando registros
	push	{r0, r1, r14};

case_space 
	cmp	r2, #spacee;
	bne	case_I;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_I
	cmp	r2, #I;
	bne	case_l0;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_l0
	cmp	r2, #l;
	bne	case_O;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #pipe;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_O
	cmp	r2, #O;
	bne	case_X;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_X
	cmp	r2, #X;
	bne	case_M;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_M
	cmp	r2, #M;
	bne	case_W0;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #W;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_W0
	cmp	r2, #W;
	bne	case_N;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #M;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
	
;________________________________________________________


	LTORG;

;________________________________________________________


case_N
	cmp	r2, #N;
	bne	case_S;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_S
	cmp	r2, #S;
	bne	case_q;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_q
	cmp	r2, #q;
	bne	case_w;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #bb;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_w
	cmp	r2, #w;
	bne	case_x;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #m;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_x
	cmp	r2, #x;
	bne	case_hash;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_hash
	cmp	r2, #hash;
	bne	case_dollar;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_dollar
	cmp	r2, #dollar;
	bne	case_perc;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_perc
	cmp	r2, #perc;
	bne	case_lpar;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_lpar
	cmp	r2, #lpar;
	bne	case_rpar;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #rpar;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_rpar
	cmp	r2, #rpar;
	bne	case_ast;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #lpar;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_ast
	cmp	r2, #ast;
	bne	case_plus;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_plus
	cmp	r2, #plus;
	bne	case_minus;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_minus
	cmp	r2, #minus;
	bne	case_slash;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_slash
	cmp	r2, #slash;
	bne	case_colon;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_colon
	cmp	r2, #colon;
	bne	case_lt;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_lt
	cmp	r2, #lt;
	bne	case_gt;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #gt;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_gt
	cmp	r2, #gt;
	bne	case_eq;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #lt;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_eq
	cmp	r2, #eq;
	bne	case_pipe;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_pipe
	cmp	r2, #pipe;
	bne	case_setl;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_setl
	cmp	r2, #setl;
	bne	case_setr;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #setr;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_setr
	cmp	r2, #setr;
	bne	case_n0;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #setl;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_n0
	cmp	r2, #n0;
	bne	case_n6;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_n6
	cmp	r2, #n6;
	bne	case_n8;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #n9;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_n8
	cmp	r2, #n8;
	bne	case_n9;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, r1;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;
case_n9
	cmp	r2, #n9;
	bne	case_default;
	
	mov	r1, r2;
	
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;
	
	sub	r2, #0x01;
	strb	r2, [r0];
	
	mov	r2, #n6;
	bl	LCD_Data;
	
	mov	r2, #0x01;
	b	lrcend;

case_default
	mov	r2, #0x00;

lrcend

;retornando
	pop	{r0, r1, r14};
	bx	r14;

;________________________________________________________


	LTORG;

;________________________________________________________

	
LCD_Repeat_Char
;reutiliza valores da lista
;recebe um index especifico em r2

;preservando registros
	push	{r0 - r2, r14};

;transferindo o parametro
	mov	r1, r2;
	
;setando a posição do LCD
	ldr	r0, =Position;
	ldr	r2, [r0];
	
	bl	LCD_Command;

;decrementando a variavel de controle de posição
	sub	r2, #0x01;
	strb	r2, [r0];
	
;imprimindo no LCD
	mov	r2, r1;
	bl	LCD_Data;
	
;retornando
	pop	{r0 - r2, r14};
	bx	r14;
	
;________________________________________________________



LCD_Data_New
;nova função de impressão
;recebe o caractere em r2

;preservando registros
	push	{r0 - r2, r14};

;verificando se é possivel reciclar o caractere
	mov	r1, r2;
	bl	LCD_Reuse_Char;
	
	cmp	r2, #0x01
	bne	pk0ldn;
	
	b	ldnend;---se reciclado, finaliza a subrotina
	
pk0ldn

;verificando se o caractere tem registro na lista
	mov	r2, r1;
	bl	List_Exist;
	
	cmp	r2, #0x00;
	beq	pk1ldn;---se nao tiver registro, registra e imprime
	
;se ja tiver registro, busca seu index e imprime
	mov	r2, r1;
	bl	List_Search_Index;
	
;com o index em r2, seta a primeira linha do LCD e imprime
	mov	r1, r2;
	mov	r2, #0x80;
	bl	LCD_Command;
	
;imprimindo
	mov	r2, r1;
	bl	LCD_Repeat_Char;
	
	b	ldnend;

	
pk1ldn
	
;verificando se ha espaço na lista 
	ldr	r0, =Index;
	ldrb	r2, [r0];
	
	cmp	r2, #0x08;
	bmi	pk2ldn;---se r2 for menor, ha espaço na lista
	
;se nao houver espaço na lista, imprime o caractere especial
	ldr	r0, =Position;
	ldrb	r2, [r0];
	bl	LCD_Command;
	
;decrementando Position
	sub	r2, #0x01;
	strb	r2, [r0];
	
;imprimindo caractere especial
	mov	r2, #0xff;
	bl	LCD_Data;
	
	b	ldnend;
	
	
pk2ldn

;adicionando na lista 
	mov	r2, r1;
	bl	List_Add;
	
;registrando bitmap
	bl	LCD_DataSwitch;
	
;atualizando ConstCommand
	ldr	r0, =ConstCommand;
	ldrb	r2, [r0];
	
	add	r2, #0x08;
	
	strb	r2, [r0];
	
;atualizando o Index
	ldr	r0, =Index;
	ldrb	r2, [r0];
	
	add	r2, #0x01;
	
	strb	r2, [r0];
	
ldnend

;retornando
	pop	{r0 - r2, r14};
	bx	r14;
	
;________________________________________________________

	end;
	