.include "m328Pdef.inc"
 .def pin_led = r21
 .def cero = r22
 .def led_estado = r23 ;1 si debe prenderse, 0 en caso contrario
 .def temp = r24

 ;.equ parte_A = 1
 .equ parte_B = 1
 
 ;Inicio del codigo
 .CSEG
.ORG	0x0000

RJMP	inicio

.ORG	INT_VECTORS_SIZE

inicio:
 .ifdef parte_A

 ;El pin 2 del puerto D se define como salida, el resto como entrada
 ldi pin_led, 0x04
 out DDRD, pin_led


 main:
	out PORTD, pin_led
	rcall delay_sec
	out PORTD, cero
	rcall delay_sec
	rjmp main

 .endif

 .ifdef parte_B


 rjmp reset

 .org INT0addr
 jmp interrupt_int0

 .org INT1addr
 jmp interrupt_int1


 reset:

	ldi pin_led, 0x02
	; Definir a int0 e int1 como interrupciones
	ldi temp, 0x03
	out EIMSK, temp

	ldi TEMP, 0x0F ; Interrumpir sólo por flanco ascendente
	sts EICRA, temp

	ldi cero, 0

	out DDRD, pin_led

	ldi led_estado, 0

	sei

 main:
	cp led_estado, cero
	brne blink
	rjmp main

	blink:
		out PORTD, pin_led
		rcall delay_sec
		out PORTD, cero
		rcall delay_sec
		rjmp main
 ;Si hay una interrupción en int0, encender el led
 interrupt_int0:
	ldi led_estado, 1
	out PORTD, pin_led
reti
 ;Si hay una interrupción en int1, apagar el led
 interrupt_int1:
	ldi led_estado, 0
	out PORTD, cero
reti

 .endif

 ; Delay 8 000 000 cycles
; 1s at 8.0 MHz
 delay_sec:
	 ldi r18, 41
	 ldi r19, 150
	 ldi r20, 128
	 L1: dec r20
	 brne L1
	 dec r19
	 brne L1
	 dec r18
	 brne L1
ret
