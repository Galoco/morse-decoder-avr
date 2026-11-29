.include "m328Pdef.inc"
.def pin_led = r21
.def cero = r22

.equ parte_A = 1

;Inicio del codigo

.CSEG
.ORG	0x0000

RJMP	inicio

.ORG	INT_VECTORS_SIZE

inicio:

.ifdef parte_A

; el pin 0 del puerto D (pin 2 del atmega328p) se define como salida, el resto como entrada
ldi pin_led, 0x04
out DDRD, pin_led


main:
	out PORTD, pin_led
	rcall delay_sec
	out PORTD, cero
	rcall delay_sec
	rjmp main

.endif


delay_sec:
	; Delay 8 000 000 cycles
	; 1s at 8.0 MHz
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
