	include	_STM32F103C8_Address.s;
		
	global	AuxT01
	global	AuxT02
	global	AuxT03
	global	AuxT04
	global	AuxT05
	global	AuxT06
		
	extern	LCD_Data_New;
	extern	LCD_Data;
	extern	LCD_Command;
	extern	LCD_Clear;
		
	extern	RPM_Max;
	extern	RPM_Goal;
	extern	PWM_Pass;
	extern	PWM_pstOn;
	extern	RPM_Ctrl;
	extern	Process_Time;


	extern	Rev_Cnt;
	extern	Stk_Reload;

	extern	Layout_N;
	extern	Event;
	extern	StateMachi_N;
		
	extern	Position;
		
	extern	Up;
	extern	Down;
	extern	Left;
	extern	Right;
	extern	Confirm;
	extern	Update;
		
	extern	LCD_Old;
		
	extern	BCD_RPM_Max;
	extern	BCD_RPM_Current;
	extern	BCD_RPM_Goal;
	extern	BCD_PWM_Pass;
	extern	BCD_PWM_Current;
	extern	BCD_Process_Time;
		
	extern	RPM_Current;
	extern	PWM_Current;
		
	extern	ASCII_Convert;
			
		
;_______________________________________________________________



	area	LCD_Update_Aux_Code, code, readonly;

		
AuxT01

;preservando r14;
	push	{r0 - r2, r14};


;enviando layout do LCD
	mov	r2, #R;
	bl	LCD_Data_New;
	
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
	
;carregando a variavel BCD_RPM_Current 
;-------------------
	ldr	r0, =BCD_RPM_Current;
	ldrh	r2, [r0];
	lsr	r2, #12;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldrh	r2, [r0];
	lsr	r2, #8;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldrh	r2, [r0];
	lsr	r2, #4;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldrh	r2, [r0];
	and	r2, #0xf;
	bl	ASCII_Convert;
;-------------------
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
;segunda linha
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #X;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
;carregando a variavel BCD_RPM_Max
;-------------------
	ldr	r0, =BCD_RPM_Max;
	ldrh	r2, [r0];
	lsr	r2, #12;
	bl	ASCII_Convert;

	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Max;
	ldrh	r2, [r0];
	lsr	r2, #8;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Max;
	ldrh	r2, [r0];
	lsr	r2, #4;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Max;
	ldrh	r2, [r0];
	and	r2, #0xf;
	bl	ASCII_Convert;

	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
;carregando a variavel BCD_PWM_Current 
;-------------------
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #W;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
;-------------------
	ldr	r0, =BCD_PWM_Current;
	ldrh	r2, [r0];
	lsr	r2, #8;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_PWM_Current;
	ldrh	r2, [r0];
	lsr	r2, #4;
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_PWM_Current;
	ldrh	r2, [r0];
	and	r2, #0xf;
	bl	ASCII_Convert;
	
	bl	LCD_Data_New;
;-------------------
	mov	r2, #perc;
	bl	LCD_Data_New;

	
	pop	{r0 - r2, r14};
	bx	r14;
	
;________________________________________________________


	LTORG;

;________________________________________________________

AuxT02

;preservando r14;
	push	{r0 - r2, r14};
	

;enviando layout do LCD
	mov	r2, #R;
	bl	LCD_Data_New;
	
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #G;
	bl	LCD_Data_New;
	
	mov	r2, #o;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
	
;carregando a variavel BCD
;-------------------------
	ldr	r0, =BCD_RPM_Goal
	ldrh	r2, [r0];
	lsr	r2, #12;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Goal;
	ldrh	r2, [r0];
	lsr	r2, #8;
	and	r2, #0xf;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Goal;
	ldrh	r2, [r0];
	lsr	r2, #4;
	and	r2, #0xf;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_RPM_Goal;
	ldrh	r2, [r0];
	and	r2, #0xf;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
;-------------------------
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
;segunda linha, primeira posição
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #setl;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	mov	r2, #setr;
	bl	LCD_Data_New;
	
	pop	{r0 - r2, r14};
	bx	r14;
AuxT03

;preservando r14;
	push	{r0 - r2, r14};
	
;enviando layout do LCD
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #W;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #S;
	bl	LCD_Data_New;
	
	mov	r2, #t;
	bl	LCD_Data_New;
	
	mov	r2, #e;
	bl	LCD_Data_New;
	
	mov	r2, #p;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
	
	mov	r2, #plus;
	bl	LCD_Data_New;
;carregando variavel BCD
;-----------------------
	ldr	r0, =BCD_PWM_Pass;
	ldrh	r2, [r0];
	lsr	r2, #4;
	and	r2, #0xf;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
	
	ldr	r0, =BCD_PWM_Pass;
	ldrh	r2, [r0];
	and	r2, #0xf;
	bl	ASCII_Convert;
	bl	LCD_Data_New;
;-----------------------
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
;segunda linha, primeira posição
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #setl;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	mov	r2, #setr;
	bl	LCD_Data_New;
	
	pop	{r0 - r2, r14};
	bx	r14;
AuxT04

;preservando r14;
	push	{r0 - r2, r14};
	
;enviando layout do LCD
	mov	r2, #C;
	bl	LCD_Data_New;
	
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #U;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #S;
	bl	LCD_Data_New;
	
	mov	r2, #t;
	bl	LCD_Data_New;
	
	mov	r2, #e;
	bl	LCD_Data_New;
	
	mov	r2, #p;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
;carregando variavel BCD
;------------------------
	ldr	r0, =Process_Time;
	ldrh	r2, [r0];
	bl	ASCII_Convert;
	bl	LCD_Data_New;
;------------------------
	mov	r2, #s;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
;segunda linha, primeira posição
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #setl;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	mov	r2, #setr;
	bl	LCD_Data_New;
	
	pop	{r0 - r2, r14};
	bx	r14;
;________________________________________________________


	LTORG;

;________________________________________________________

AuxT05

;preservando r14;
	push	{r0 - r2, r14};
	
;enviando layout do LCD
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #W;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #S;
	bl	LCD_Data_New;
	
	mov	r2, #e;
	bl	LCD_Data_New;
	
	mov	r2, #t;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
;carregando variavel BCD
;--------------------------------
	ldr	r0, =PWM_pstOn;
	ldrb	r2, [r0];
	bl	ASCII_Convert;
	bl	LCD_Data_New;
;--------------------------------
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
;segunda linha, primeira posição
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #n2;
	bl	LCD_Data_New;
	
	mov	r2, #n5;
	bl	LCD_Data_New;
	
	mov	r2, #perc;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #n5;
	bl	LCD_Data_New;
	
	mov	r2, #n0;
	bl	LCD_Data_New;
	
	mov	r2, #perc;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #n7;
	bl	LCD_Data_New;
	
	mov	r2, #n5;
	bl	LCD_Data_New;
	
	mov	r2, #perc;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #n1;
	bl	LCD_Data_New;
	
	mov	r2, #n0;
	bl	LCD_Data_New;
	
	mov	r2, #n0;
	bl	LCD_Data_New;
	
	mov	r2, #perc;
	bl	LCD_Data_New;
	
	pop	{r0 - r2, r14};
	bx	r14;
AuxT06

;preservando r14;
	push	{r0 - r2, r14};
	
;enviando layout do LCD
	mov	r2, #C;
	bl	LCD_Data_New;
	
	mov	r2, #T;
	bl	LCD_Data_New;
	
	mov	r2, #R;
	bl	LCD_Data_New;
	
	mov	r2, #L;
	bl	LCD_Data_New;
	
	mov	r2, #colon;
	bl	LCD_Data_New;
	
	mov	r2, #A;
	bl	LCD_Data_New;
	
	mov	r2, #N;
	bl	LCD_Data_New;
	
	mov	r2, #A;
	bl	LCD_Data_New;
	
	mov	r2, #L;
	bl	LCD_Data_New;
	
	mov	r2, #O;
	bl	LCD_Data_New;
	
	mov	r2, #G;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	mov	r2, #P;
	bl	LCD_Data_New;
	
	mov	r2, #W;
	bl	LCD_Data_New;
	
	mov	r2, #M;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
;segunda linha, primeira posição
	ldr	r0, =Position;
	mov	r2, #0x8f;
	strb	r2, [r0];
	
	mov	r2, #setl;
	bl	LCD_Data_New;
	
	mov	r2, #spacee;
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	bl	LCD_Data_New;
	
	pop	{r0 - r2, r14};
	bx	r14;

;_______________________________________________________________


	end;


