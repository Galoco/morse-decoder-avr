;
; tp2_cofonepolack.asm
;
;
;TP2 - Interrupciones externas  memoria EEPROM
; 
; Dos pulsadores por interrupcion externa, lectura y escritura de la EEPROM y una tabla en un display de 7 segmentos.
; 
; Created: 29/11/2022 13:08:04
; Author : Dell
;

;Definicion de Constantes:
;CONSTANTES PARA PULSADORES
.equ    PULS_PORT_DIR	=	DDRD; para puertos
.equ    PULS_PORT_IN	=	PIND; para handlers
.equ    PUL1_PIN		=	2; conf puertos y handlers
.equ    PUL2_PIN		=	3; conf puertos y handlers
;CONSTANTES PARA ZONA A A D DEL DISPLAY
.equ	DISPLAY_PORTad_DIR	=	DDRB; puertos
.equ	DISPLAY_PORTad		=	PORTB; mostrar display
.equ    LEDa_PIN			=	0; 
.equ    LEDb_PIN			=	1
.equ    LEDc_PIN			=	2
.equ    LEDd_PIN			=	3
.equ	DISPLAY_PORTad_MASK =	0x0F	;0000 1111, mostrar display
;CONTES APRA ZONA E A G DEL DISPLAY
.equ	DISPLAY_PORTeg_DIR	=	DDRC; puertos
.equ	DISPLAY_PORTeg		=	PORTC; mostrar display
.equ    LEDe_PIN			=	0; puertos
.equ    LEDf_PIN			=	1
.equ    LEDg_PIN			=	2
.equ	DISPLAY_PORTeg_MASK =	0x70	;0111 0000

;REGISTROS A UTILIZAR
.def 	temp		=	R16
.def	temp_2		=	R17
.def	eeprom_addr_low	=	R18
.def	eeprom_addr_high=	R19
.def	valort		=	R20
.def	valorfin	=	R21
.def	contador		=	R22
.def	reg_valor		=	R24

;Definicion de variables en RAM:

.DSEG
.ORG	SRAM_START


;Inicio del codigo

.CSEG
.ORG	0x0000

	RJMP	inicio

.ORG	INT0addr
	RJMP	handler_int0
.ORG	INT1addr
	RJMP	handler_int1

.ORG	INT_VECTORS_SIZE


inicio:

	;Inicializacion del Stack Pointer:
	LDI		temp, HIGH(RAMEND)
	OUT		SPH, temp
	LDI		temp, LOW(RAMEND)
	OUT		SPL, temp
	CLR		temp

	;Configuramos los puertos
	RCALL	configurar_puertos

	;Configuramos interrupciones
	RCALL	configurar_int0
	RCALL	configurar_int1

	;Habilitamos interrupciones
	RCALL	habilitar_int0
	RCALL	habilitar_int1

	;*****************************
	;cargo la tabla en la EEPROM por unica vez
	;*****************************
	;.equ HEX_A	= 0xF7
	;.equ HEX_B	= 0x7C
	;.equ HEX_C	= 0x39
	;.equ HEX_D	= 0x5E
	;.equ HEX_E	= 0x79
	;.equ HEX_F	= 0x71
	;
	;LDI		eeprom_addr_low, HIGH(ESTADO << 1)
	;LDI		eeprom_addr_high, LOW(ESTADO << 1)
	;;
	;LDI	valort,HEX_A 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;LDI	valort,HEX_B 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;LDI	valort,HEX_C 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;LDI	valort,HEX_D 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;LDI	valort,HEX_E 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;LDI	valort,HEX_F 		
	;CALL	escribir_EEPROM
	;INC		eeprom_addr_low
	;
	
	;
	;Corremos prueba de display
	RCALL	chequeo_display

	;Mostramos valor inicial
	RCALL	display_valor_inicial

	;Seteamos el flag global de interrupciones del SREG
	SEI

main_loop:
	RJMP	main_loop


;**********************************************
;CONFIGURACION DE PUERTOS
;**********************************************

configurar_puertos:
; Pulsadores:
; Quiero DDD2 y DDD3 en 0 porque son entradas, => hago una AND con una "mascara" negada que tenga 1s en 
; los bits 2 y 3, el resto son 0s. De esta forma solo modifico los bits que necesito.
	IN		temp, PULS_PORT_DIR
	ANDI	temp, ~((1<<PUL1_PIN) | (1<<PUL2_PIN))
	OUT		PULS_PORT_DIR, temp; PULS_PORT_DIR = 0b xxxx 00xx

; Display:
; Todos los puertos del Display tienen que estar como salida, => hago una OR con una "mascara" que tenga
; 1s en los bits que necesito modificar
; Por temas de consumo tengo el Display dividido en 2 puertos

	IN		temp, DISPLAY_PORTad_DIR
	ORI		temp, (1<<LEDa_PIN) | (1<<LEDb_PIN) | (1<<LEDc_PIN) | (1<<LEDd_PIN); temp = 
	OUT		DISPLAY_PORTad_DIR, temp

	IN		temp, DISPLAY_PORTeg_DIR
	ORI		temp, (1<<LEDe_PIN) | (1<<LEDf_PIN) | (1<<LEDg_PIN)
	OUT		DISPLAY_PORTeg_DIR, temp

	RET

;**********************************************
;CONFIGURO INTERRUPCIONES
;**********************************************

; Para configurar las interrupciones tengo que usar instrucciones de LDS y STS porque EICRA esta fuera de los I/O Registers
configurar_int0:
	LDS		temp, EICRA
	ORI		temp, (1<<ISC00) | (1<<ISC01); Para configurar INT0 como flanco ascendente necesito el EICRA como 0b0000 0011
	STS		EICRA, temp
	RET

configurar_int1:
	LDS		temp, EICRA
	ORI		temp, (1<<ISC10) | (1<<ISC11); Para configurar INT1 como flanco ascendente necesito el EICRA como 0b0000 1100
	STS		EICRA, temp
	RET

;Para habilitar las interrupciones puedo usar instrucciones de I/O (IN y OUT) porque el EIMSK esta dentro de los I/O Reg.
habilitar_int0:
	IN		temp, EIMSK
	ORI		temp, (1<<INT0)
	OUT		EIMSK, temp
	RET

habilitar_int1:
	IN		temp, EIMSK
	ORI		temp, (1<<INT1)
	OUT		EIMSK, temp
	RET
	

;**********************************************
;SECUENCIA DE INICIO PARA CHEQUEAR EL DISPLAY
;**********************************************

chequeo_display:
	
	LDI		reg_valor, 0x0A
	RCALL	mostrar_display
	RCALL	delay500ms

	LDI		reg_valor, 0x0B
	RCALL	mostrar_display
	RCALL	delay500ms

	LDI		reg_valor, 0x0C
	RCALL	mostrar_display
	RCALL	delay500ms

	LDI		reg_valor, 0x0D
	RCALL	mostrar_display
	RCALL	delay500ms

	LDI		reg_valor, 0x0E
	RCALL	mostrar_display
	RCALL	delay500ms

	LDI		reg_valor, 0x0F
	RCALL	mostrar_display
	RCALL	delay500ms

	RET

;**********************************************
;MUESTRA DEL VALOR EN DISPLAY
;**********************************************

mostrar_display:
	RCALL	lookup_table_eeprom
	RET
tabla_09:
	
	LDI		ZL,LOW (TABLA_CONVERSOR_DISPLAY << 1)	
	LDI		ZH,HIGH(TABLA_CONVERSOR_DISPLAY << 1)							
	ADD		ZL,reg_valor				
	CLR		temp			
	ADC		ZL,temp
				
	LPM		valort, Z
	JMP		mostrar


lookup_table_eeprom:
	PUSH	ZH
	PUSH	ZL
	PUSH	temp
	PUSH	eeprom_addr_low
	PUSH	eeprom_addr_high

	;chequeo si estoy en tabla eeprom o en la otra
	CPI		reg_valor, 0x0A
	BRLO	tabla_09

	LDI		eeprom_addr_low, LOW(TABLA_EEPROM << 1)
	LDI		eeprom_addr_high, HIGH(TABLA_EEPROM << 1)

	MOV		temp_2, reg_valor
	SUBI	temp_2, 0x0A

	ADD		eeprom_addr_low, temp_2
	CLR		temp_2
	ADC		eeprom_addr_high, temp_2

	CALL	leer_EEPROM


mostrar:
	PUSH	temp
	
	MOV		temp, valort
	ANDI	temp, DISPLAY_PORTeg_MASK		;Me quedo con la parte baja
	SWAP	temp
	OUT		DISPLAY_PORTeg,temp

	MOV		temp, valort
	ANDI	temp, DISPLAY_PORTad_MASK
	OUT		DISPLAY_PORTad,temp  

	POP		temp
	POP		eeprom_addr_high
	POP		eeprom_addr_low
	POP		temp
	POP		ZL
	POP		ZH
	
	RET

;**********************************************
;LECTURA EEPROM
;**********************************************

leer_EEPROM:
; Hasta que el bit EEPE del EE Control Reg. no este seteado en 0 no se habilita la lectura
	SBIC	EECR, EEPE
	RJMP	leer_EEPROM

	OUT		EEARH, eeprom_addr_high
	OUT		EEARL, eeprom_addr_low
	
	;En el EECR habilito el Read Enable
	SBI		EECR, EERE
	;Leo del EE Data Register
	IN		valort, EEDR

	RET

escribir_EEPROM:
	SBIC	EECR, EEPE
	RJMP	escribir_EEPROM

	OUT		EEARH, eeprom_addr_high
	OUT		EEARL, eeprom_addr_low

	OUT		EEDR, valort

	SBI		EECR, EEMPE

	SBI		EECR, EEPE

	RET


;**********************************************
;muestra el valor en el que quedo anteriormente
;**********************************************

display_valor_inicial:
	PUSH	eeprom_addr_low
	PUSH	eeprom_addr_high
	
	LDI		eeprom_addr_low, LOW(ESTADO << 1)	
	LDI		eeprom_addr_high,HIGH(ESTADO << 1)

	CALL	leer_EEPROM				
	MOV		reg_valor, valort

	POP		eeprom_addr_low
	POP		eeprom_addr_high

	RCALL	mostrar_display

	RET

;**********************************************
;HANDLER INTERRUPCIONES
;**********************************************

handler_int0:
	PUSH	temp
	IN		temp, SREG  ;Guardo el SREG en el stack
	PUSH	temp

	RCALL	debounce_time

	SBIC	PULS_PORT_IN, PUL1_PIN

	RCALL	incrementar_posicion

	POP		temp
	OUT		SREG, temp  ;Recupero el SREG
	POP		temp

	RETI

handler_int1:

	PUSH	temp
	IN		temp, SREG  ;Guardo el SREG en el stack
	PUSH	temp

	RCALL	debounce_time

	SBIC	PULS_PORT_IN, PUL2_PIN

	RCALL	decrementar_posicion

	POP		temp
	OUT		SREG, temp  ;Recupero el SREG
	POP		temp

	RETI

;**********************************************
;MOVIMIENTOS DE PUNTEROS
;**********************************************

incrementar_posicion:

	; Leo la ultima direccion de memoria y comparo si se llego al final
	CPI		reg_valor, 0x0F
	BREQ	fin_increm_pos
	; Incremento para armar la direccion de la proxima posicion a leer
	INC		reg_valor

	RCALL	mostrar_display

	; Preparo para actualizar la ultima posision
	MOV		valort, reg_valor

	;Apunto a la epprom
	LDI		eeprom_addr_low, LOW(ESTADO << 1)	
	LDI		eeprom_addr_high,HIGH(ESTADO << 1)

	RCALL	escribir_EEPROM	;Guardo parametro en la EEPROM


fin_increm_pos:	
	RET

decrementar_posicion:
	; Leo la ultima direccion de memoria y comparo si se llego al principio
	CPI		reg_valor, 0x00
	BREQ	fin_decrem_pos
	; Incremento para armar la direccion de la proxima posicion a leer
	dec		reg_valor

	RCALL	mostrar_display

	; Preparo para actualizar la ultima posision
	MOV		valort, reg_valor

	;Apunto a la epprom
	LDI		eeprom_addr_low, LOW(ESTADO << 1)	
	LDI		eeprom_addr_high,HIGH(ESTADO << 1)

	RCALL	escribir_EEPROM	;Guardo parametro en la EEPROM


fin_decrem_pos:	
	RET

;**********************************************
;DELAYS 
;**********************************************

delay500ms:
; Retardo 500ms
; Delay aprox 8 000 000 cycles
; 500ms at 16.0 MHz
	LDI		temp, 41
	LDI		temp_2, 150
	LDI		contador, 128
L1: 
	DEC		contador
	BRNE	L1
	DEC		temp_2
	BRNE	L1
	DEC		temp
	BRNE	L1

	RET


debounce_time:
	PUSH	temp	
    EOR     temp, temp
loop_retardo_debounce:
    RCALL   retardo_5ms
    INC     temp
    CPI     temp, 10
    BRNE    loop_retardo_debounce
	POP		temp
    
	RET		

retardo_5ms:
	LDI		temp_2, 132 
	LOOP0:
	LDI		contador, 200
	LOOP1:
	DEC		contador
	BRNE	LOOP1
	DEC		temp_2
	BRNE	LOOP0
	
	RET

;**********************************************
;TABLAS
;**********************************************
.CSEG
TABLA_CONVERSOR_DISPLAY: .db 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x67

.ESEG

TABLA_EEPROM: .db	0xF7, 0x7C, 0x39, 0x5E, 0x79, 0x71
ESTADO: .byte 1
