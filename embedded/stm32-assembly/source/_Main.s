	include	_STM32F103C8_Address.s;
	export	__main;

	extern	CLKs_Enables;
		
	extern	LCD_Init;
	extern	LCD_InitNew;
	extern	LCD_Update;
		
	extern	_VarsInit;
		
	extern	Kp_read;
		
	extern	LED_Ctrl_Init;
	extern	LEDs_Ctrl_Update;
		
	extern	ADC_OnOffRead;
	extern	ADC_Init;
		
	extern	SysTick_Init;
	extern	SysTickUpdate;
		
	extern	PWM_Init;
	extern	PWM_Update;
	extern	RPM_Max_Meas;
		
	extern	InterrupRequest_Init;
				
;________________________________________________________

		
	area	m__Main_Code, code, readonly;
	
	
__main

;inicializações	
	bl	CLKs_Enables;--------
	bl	LCD_InitNew;---------
	bl	_VarsInit;-----------
	bl	LED_Ctrl_Init;-------
	bl	ADC_Init;------------
	bl	PWM_Init;------------
	bl	InterrupRequest_Init;
	
;mensuração do RPM máximo do fan
	bl	RPM_Max_Meas;
	bl	SysTick_Init;
	
pk0
	bl	SysTickUpdate;
	bl	ADC_OnOffRead;
	bl	LCD_Update;
	bl	Kp_read;
	bl	LEDs_Ctrl_Update;
	bl	PWM_Update;
	
	b	pk0;
	
	
;________________________________________________________

	b	__main;
	end