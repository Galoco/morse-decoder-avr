
.INCLUDE "m328pdef.inc"

/* Estado a Trabajar */
.equ	ESTADO_PUNTO = 0
.equ	ESTADO_LINEA = 1
.equ	ESTADO_LETRA = 2
.equ	ESTADO_PALABRA = 3
.equ	QUEDARSE = 4

/* Estado Programa */
.equ	FALTA_AJUSTAR = 5
.equ	AJUSTANDO = 6
.equ	APTO = 7

/* Estado General */
.equ	ESCUCHANDO = 8
.equ	SILENCIO = 9

/* Recibo 4 puntos para ajustar la duración */
.equ	MAX_PUNTOS_AJUSTE = 4

.equ	F_CPU		= 16000000								; Freq of the CM
.equ	baud		= 9600									; Baudrate
.equ	bps			= ((F_CPU/16/baud) - 1)					; Baud Prescale

.def	duracion_punto_low = r0
.def	duracion_punto_high = r1

.def	dos_puntos_low = r2			
.def	dos_puntos_high = r3

.def	cuatro_puntos_low = r4		
.def	cuatro_puntos_high = r5

.def	contador = r6				
.def	contador_ajuste = r7	
.def	contador_overflow = r8		

.def	temp = r16
.def	temp_2 = r17

.def	senial_low = r18			
.def	senial_high = r19

.def	silencio_low = r20			
.def	silencio_high = r21

.def	estado_programa = r22		
.def	estado_general = r23
.def	trabajar_en = r24

.def	reg_letra = r25


.DSEG
.ORG SRAM_START

letra_ram: .byte 1

.CSEG
.org 0x0000
	RJMP inicio
.org ICP1addr
	RJMP Handler_ICP1addr
.org OVF1addr
	RJMP Handler_OVF1addr
.org URXCaddr
	RJMP Handler_URXCaddr

inicio:
	; Inicializacion del Stack Pointer:
	LDI		temp, HIGH(RAMEND)
	OUT		SPH, temp
	LDI		temp, LOW(RAMEND)
	OUT		SPL, temp

	RCALL	configure_timer
	RCALL	configure_ports
	RCALL	Config_Serial

	LDI		estado_programa, FALTA_AJUSTAR
	CLR		duracion_punto_low
	CLR		duracion_punto_high

	CLR		contador
	CLR		contador_ajuste
	CLR		contador_overflow

	LDI		XL, low(letra_ram)
	LDI		XH, high(letra_ram)

	SEI

main_loop:
	CPI		trabajar_en, QUEDARSE
	BREQ	main_loop

	CLR		contador_overflow

	CPI		trabajar_en, ESTADO_PUNTO
	BREQ	trabajar_punto

	CPI		trabajar_en, ESTADO_LINEA
	BREQ	trabajar_linea

	CPI		trabajar_en, ESTADO_LETRA
	BREQ	trabajar_letra

	CPI		trabajar_en, ESTADO_PALABRA
	BREQ	trabajar_palabra

	CLR		trabajar_en
	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop


/* ------------------------------------ Configuraciones ---------------------------------------------*/
configure_ports:
; Puerto Serie | PD0 Recibe | PD1 Transmite
	IN		temp, DDRD
	ORI		temp, 0x02
	OUT		DDRD, temp

	RET

configure_timer:
; ICES1 (Input Capture Edge Select): '1' for rising edge, '0' for falling edge
; CS12 CS11 CS10 = 0 0 0 -> No clock Source
	LDI		temp, (1 << ICES1) | (0 << CS12) | (0 << CS11) | (0 << CS10)
	STS		TCCR1B, temp

; ICIE1?Timer/Counter 1, Input Capture Interrupt Enable
; TOIE1?Timer/Counter 1, Overflow Interrupt Enable
	LDI		temp, (1 << ICIE1) | (1 << TOIE1)
	STS		TIMSK1, temp
	
	RET

Config_Serial:
	LDI		temp, LOW(bps)
	LDI		temp_2, HIGH(bps)

	initUART:
	STS		UBRR0L, temp
	STS		UBRR0H, temp_2


	LDI		temp, (1 << RXCIE0) | (1 << RXEN0)| (1 <<TXEN0) 
	STS		UCSR0B, temp

	; Sets the number of data bits in a frame the receiver and transmitter use (011 = 8-bit)
	LDI		temp, (1 << UCSZ01) | (1 << UCSZ00)
	STS		UCSR0C, temp

	RET

/* -------------------------------- Funciones para Trabajar ---------------------------------------------*/
trabajar_punto:
	; No trabajo con símbolos de 9 o más caracteres 
	INC		contador
	MOV		temp, contador
	CPI		temp, 9
	BREQ	error

	; Agrego un cero -> punto
	LD		reg_letra, X
	LSL		reg_letra
	ORI		reg_letra, 0x00
	ST		X, reg_letra
	
	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop

trabajar_linea:
	; No trabajo con símbolos de 9 o más caracteres 
	INC		contador
	MOV		temp, contador
	CPI		temp, 9
	BREQ	error

	; Agrego un uno -> linea
	LD		reg_letra, X
	LSL		reg_letra
	ORI		reg_letra, 0x01
	ST		X, reg_letra
	
	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop

error:
	CLR		contador
	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop

trabajar_letra:
	; Cargo el conjunto de caracteres y lo decodifico con su respectiva tabla
	LD		reg_letra, X
	RCALL	decodificar_letra

	LDI		temp, 0
	ST		X, temp

	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop

trabajar_palabra:
	LD		reg_letra, X
	RCALL	decodificar_letra
	RCALL	decodificar_palabra				

	LDI		temp, 0
	ST		X, temp

	LDI		trabajar_en, QUEDARSE
	RJMP	main_loop


/* ---------------------------------- Puerto Serie ------------------------------------------------------*/
USART_Transmit:
	; Wait for empty transmit buffer
	LDS		temp, UCSR0A
	SBRS	temp, UDRE0
	RJMP	USART_TRANSMIT
	
	; Put data (reg_letra) into buffer, sends the data
	STS		UDR0, reg_letra
	RET

USART_Receive:
	; Wait for data to be received
	LDS		temp, UCSR0A
	SBRS	temp, RXC0
	RJMP	USART_Receive

	; Get and return received data from buffer
	LDS		temp, UDR0
	CPI		temp, 'R'
	BREQ	reajustar
	RET

reajustar:
	; Timer -> Pulso Ascendente
	LDI		temp, (1 << ICES1) | (1 << CS12) | (0 << CS11) | (1 << CS10)
	STS		TCCR1B, temp

	; Limpio duración anterior y registros necesarios para ajustar
	CLR		duracion_punto_low
	CLR		duracion_punto_high

	CLR		contador_ajuste
	CLR		contador

	LDI		estado_programa, FALTA_AJUSTAR
	RET

/* ---------------------------------- Handlers ------------------------------------------------------*/

; 3 Estados de Programa: FALTA_AJUSTAR, AJUSTANDO, APTO
; 2 Estados Generales: SILENCIO, ESCUCHANDO
Handler_ICP1addr:
	PUSH	temp
	IN		temp, SREG
	PUSH	temp

	CPI		estado_programa, APTO
	BREQ	Handler_ICP1
	RJMP	ajustar

	ajustar:
		CPI		estado_programa, AJUSTANDO
		BRNE	comenzar_ajuste

		; Guardo marca del Timer
		LDS		senial_low, TCNT1L
		LDS		senial_high, TCNT1H

		; Guardo duración pulso
		ADD		duracion_punto_low, senial_low
		ADC		duracion_punto_high, senial_high
			
		; Setear Timer en 0
		LDI		temp, 0
		STS		TCNT1H, temp
		STS		TCNT1L, temp

		; Timer -> Pulso Ascendente
		LDI		temp, (1 << ICES1) | (1 << CS12) | (0 << CS11) | (1 << CS10)
		STS		TCCR1B, temp

		; Veo si se cumplieron MAX_PUNTOS de ajuste
		INC		contador_ajuste
		MOV		temp, contador_ajuste
		CPI		temp, MAX_PUNTOS_AJUSTE
		BREQ	terminar_ajuste

		LDI		estado_programa, FALTA_AJUSTAR
		RJMP	fin_Handler_ICP1

	terminar_ajuste:
		; Calculo duración de 2 y 4 puntos para separar caracter, letra y palabra
		RCALL	calcular_constantes
		CLR		reg_letra
		CLR		contador
		CLR		contador_ajuste
		CLR		contador_overflow
		LDI		estado_general, SILENCIO

		RJMP	fin_Handler_ICP1

	comenzar_ajuste:
		; Arranco Timer -> Pulso Descendente
		LDI		temp, (0 << ICES1) | (1 << CS12) | (0 << CS11) | (1 << CS10)
		STS		TCCR1B, temp

		; Setear Timer en 0
		LDI		temp, 0
		STS		TCNT1H, temp
		STS		TCNT1L, temp

		LDI		estado_programa, AJUSTANDO

		RJMP	fin_Handler_ICP1



	/* ------------ Fuera del ajuste acá se trabaja con cada flanco ----------------------- */
	Handler_ICP1:
		CPI		estado_general, SILENCIO
		BREQ	handler_escuchar
		 
		handler_silencio:
			; Estoy con estado_general = ESCUCHANDO -> paso a SILENCIO
			LDI		estado_general, SILENCIO

			; Guardo duración señal
			LDS		senial_low, TCNT1L
			LDS		senial_high, TCNT1H

			; Interrupción por Flanco Ascendente
			LDI		temp, (1 << ICES1) | (1 << CS12) | (0 << CS11) | (1 << CS10)
			STS		TCCR1B, temp

			punto:
				; Si la duración del silencio es menor a 2 puntos -> punto, sino linea
				CP		senial_high, dos_puntos_high
				BRLO	es_punto
				BRNE	es_linea

				CP		senial_low, dos_puntos_low
				BRLO	es_punto
				RJMP	es_linea

			es_punto:
				LDI		trabajar_en, ESTADO_PUNTO
				RJMP	fin_Handler_ICP1

			es_linea:
				LDI		trabajar_en, ESTADO_LINEA
				RJMP	fin_Handler_ICP1

		handler_escuchar:
			; Estoy con estado_general = SILENCIO -> paso a ESCUCHANDO
			LDI		estado_general, ESCUCHANDO

			; Interrupción por Flanco Descendente
			LDI		temp, (0 << ICES1) | (1 << CS12) | (0 << CS11) | (1 << CS10)
			STS		TCCR1B, temp

			; Guardo duración silencio
			LDS		silencio_low, TCNT1L
			LDS		silencio_high, TCNT1H

			; IF Silencio < 2 puntos -> Caracter
			caracter:
				CP		silencio_high, dos_puntos_high
				BRLO	es_caracter
				BRNE	letra

				CP		silencio_low, dos_puntos_low
				BRLO	es_caracter
				RJMP	letra
			es_caracter:
				LDI		trabajar_en, QUEDARSE
				RJMP	fin_Handler_ICP1

			; IF Silencio < 4 puntos -> Letra -> Marcar listo para decodificar
			letra:
				CP		silencio_high, cuatro_puntos_high
				BRLO	es_letra
				BRNE	es_palabra

				CP		senial_low, cuatro_puntos_low
				BRLO	es_letra
				RJMP	es_palabra
			es_letra:
				LDI		trabajar_en, ESTADO_LETRA
				RJMP	fin_Handler_ICP1
			
			; IF Silencio > 4 puntos -> Palabra -> decodifico última letra y agrego espacio
			es_palabra:
				LDI		trabajar_en, ESTADO_PALABRA
				RJMP	fin_Handler_ICP1
			
fin_Handler_ICP1:
	; Setear Timer en 0
	LDI		temp, 0
	STS		TCNT1H, temp
	STS		TCNT1L, temp

	POP		temp
	OUT		SREG, temp
	POP		temp
	RETI

; Overflow para decodificar última letra/palabra y no esperar próxima interrupción
Handler_OVF1addr:
	PUSH	temp
	IN		temp, SREG
	PUSH	temp

	MOV		temp, contador_overflow
	CPI		temp, 0
	BRNE	fin_Handler_OVF1
	RCALL	decodificar_letra
	RCALL	decodificar_palabra
	
fin_Handler_OVF1:
	INC		contador_overflow
	POP		temp
	OUT		SREG, temp
	POP		temp
	RETI

; Handler para recibir por medio del puerto serie
; Si recibo 'R' reajusto
Handler_URXCaddr:
	PUSH	temp
	IN		temp, SREG
	PUSH	temp

	RCALL	USART_Receive
	
	POP		temp
	OUT		SREG, temp
	POP		temp
	RETI



/* ---------------------------------- Decodificación ---------------------------------------------------*/
decodificar_palabra:
	LDI		reg_letra, ' '
	RCALL	USART_Transmit
	RET
	
 
;Me creo una tabla por cada cantidad de caracteres que tenga la letra. Completo las combinaciones 
;que no corresponden a letras con '*' como error.


decodificar_letra:
	MOV		temp, contador

	CPI		temp, 0
	BREQ	fin_decodificar

	CPI		temp, 1
	BREQ	buscar_tabla1

	CPI		temp, 2
	BREQ	buscar_tabla2

	CPI		temp, 3
	BREQ	buscar_tabla3

	CPI		temp, 4
	BREQ	buscar_tabla4

	CPI		temp, 5
	BREQ	buscar_tabla5

	CPI		temp, 6
	BREQ	buscar_tabla6

	CPI		temp, 7
	BREQ	buscar_tabla7
	RJMP	fin_decodificar

buscar_tabla1:
	LDI		ZL, low(tabla_conversion_1 << 1)
	LDI		ZH, high(tabla_conversion_1 << 1)
	RJMP	obtener_caracter

buscar_tabla2:
	LDI		ZL, low(tabla_conversion_2 << 1)
	LDI		ZH, high(tabla_conversion_2 << 1)
	RJMP	obtener_caracter

buscar_tabla3:
	LDI		ZL, low(tabla_conversion_3 << 1)
	LDI		ZH, high(tabla_conversion_3 << 1)
	RJMP	obtener_caracter

buscar_tabla4:
	LDI		ZL, low(tabla_conversion_4 << 1)
	LDI		ZH, high(tabla_conversion_4 << 1)
	RJMP	obtener_caracter

buscar_tabla5:
	LDI		ZL, low(tabla_conversion_5 << 1)
	LDI		ZH, high(tabla_conversion_5 << 1)
	RJMP	obtener_caracter

; A partir de los 6 caracteres realizo búsqueda lineal porque la pérdida de tiempo es significativamente menor
buscar_tabla6:
	LDI		ZL, low(tabla_6 << 1)
	LDI		ZH, high(tabla_6 << 1)

	LDI		XL, low(tabla_conversion_6 << 1)
	LDI		XH, high(tabla_conversion_6 << 1)
	RJMP	loop_buscar_tabla

buscar_tabla7:
	LDI		ZL, low(tabla_7 << 1)
	LDI		ZH, high(tabla_7 << 1)

	LDI		XL, low(tabla_conversion_7 << 1)
	LDI		XH, high(tabla_conversion_7 << 1)
	RJMP	loop_buscar_tabla

obtener_caracter:
	LDI		temp, 0
	ADD		ZL, reg_letra
	ADC		ZH, temp

	LPM		reg_letra, Z
	RCALL	USART_Transmit
	RJMP	fin_decodificar

loop_buscar_tabla:
	LPM		temp, Z+
	CP		temp, reg_letra
	BREQ	fin_loop_buscar
	
	CPI		temp, 0
	BREQ	fin_loop_buscar

	LD		temp_2, X+
	rjmp	loop_buscar_tabla

fin_loop_buscar:
	MOV		ZL, XL
	MOV		ZH, XH

	LPM		reg_letra, Z
	RCALL	USART_Transmit
	RJMP	fin_decodificar
	
fin_decodificar:
	CLR		contador
	CLR		reg_letra
	RET

calcular_constantes:
	LSR		duracion_punto_high
	ROR		duracion_punto_low

	LSR		duracion_punto_high
	ROR		duracion_punto_low

	dos_puntos:
		MOV		temp, duracion_punto_low
		MOV		temp_2, duracion_punto_high

		ADD		temp, temp
		ADC		temp_2, temp_2

		MOV		dos_puntos_low, temp
		MOV		dos_puntos_high, temp_2

	cuatro_puntos:
		MOV		temp, dos_puntos_low
		MOV		temp_2, dos_puntos_high

		ADD		temp, temp
		ADC		temp_2, temp_2

		MOV		cuatro_puntos_low, temp
		MOV		cuatro_puntos_high, temp_2

	; Programa apto para usar
	LDI		estado_programa, APTO

	RET



/*
El punto es un cero y la linea es un uno. La posicion en el byte es mas alta mientras antes llego el caracter
Ej: .--. = 0000 0110
*/


tabla_conversion_1:
	.db		'E','T'

tabla_conversion_2:
	.db		'I', 'A', 'N', 'M'

tabla_conversion_3:
	.db		'S', 'U', 'R', 'W', 'D', 'K', 'G', 'O'
	
tabla_conversion_4:
	.db		'H', 'V', 'F', '*', 'L', '*', 'P', 'J', 'B', 'X', 'C', 'Y', 'Z', 'Q' 

tabla_conversion_5:
	.db		'5', '4', '*', '3', '*', '*', '*', '2', '*', '*', '*', '*', '*', '*', '*', '1', '6', '*', '*', '*', '*', '*', '*', '*', '7', '*', '*', '*', '8', '*', '9', '0'

tabla_6:
	.db		0x15, 0x33, 0xC0, 0x22, 0x1A, 0

tabla_conversion_6:
	.db		'.', ',', '?', '/', '@', 0

tabla_7:
	.db		"0x09", 0, 0

tabla_conversion_7:
	.db		"$", 0
