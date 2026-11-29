;
; tp4_cofonepolack.asm
;
; Created: 12/12/2022 15:09:03
; Author : Dell
;

;Los 4 leds van conectados al puerto C en los pines 0 a 3
 ;La interfaz serie esta en el puerto D, RX corresponde a PD0 y TX a PD1

 .EQU LED_PORT = PORTC
 .EQU LED_DIR = DDRC
 .EQU PINLED1 = 0
 .EQU PINLED2 = 1
 .EQU PINLED3 = 2
 .EQU PINLED4 = 3
 .EQU CLEAR_LED = 0xF0
 .EQU MASK_LED = 0x0F


 .EQU F_CPU = 16000000 ;Freq of the CM
 .EQU baud = 9600 ; baudrate
 .EQU bps = ((F_CPU/16/baud) - 1) ; baud prescale

 ;Registros auxiliares para realizar operaciones
 .def aux = R16
 .def temp = R17
 .def estado = R18

 ; Se inicializa la RAM
 .DSEG
 .ORG SRAM_START

 ;INicio del codigo
 .CSEG
 .ORG 0x0000
 RJMP inicio
 .ORG 0x0024 ;RX
 RJMP handler_rec
 .ORG 0x0028 ;TX
 RJMP handler_trans
 .org INT_VECTORS_SIZE

 ; Se inicializa el Stack Pointer al final de la RAM utilizando la definicion global RAMEND
 inicio:
 LDI aux, HIGH(RAMEND)
 OUT sph, aux


 LDI aux, LOW(RAMEND)
 OUT spl, aux

 ;Se configuran los puertos y la interfaz serie y se habilitan las interrupciones globales
 RCALL configure_ports
 RCALL Config_Serial
 SEI

 RCALL primer_caracter

 main_loop:
 RJMP main_loop ;El programa se queda en loop hasta que se active una interrupcion


 /******************************************************************************
 Configuracion inicial
 ******************************************************************************/

 ;Configura los puertos del microcontrolador
 configure_ports:
 IN aux, LED_DIR
 ORI aux, MASK_LED
 OUT LED_DIR , aux ;Define como salida los puertos C0 C1 C2 C3
 IN aux, LED_PORT
 ANDI aux, CLEAR_LED
 OUT LED_PORT , aux ;inicializa apagados a los leds
 RET

 ;Configura la interfaz serie e inicializa la usart
 Config_Serial:
 LDI aux, LOW(bps) ; load baud prescale
 LDI temp, HIGH(bps) ; into temp:aux

 initUART:
 STS UBRR0L, aux ; load baud prescale
 STS UBRR0H, temp ; to UBRR0

 LDI aux, (0<<UMSEL00) | (0<<UPM00) | (0<<USBS0) | (3<<UCSZ00) ;8bits, no parity, 1stop bit, async usart
 STS UCSR0C, aux
 LDI aux, (1<<RXEN0) | (1<<TXEN0) | (0<<UCSZ02) | (1<<TXCIE0) | (1<<RXCIE0) ;Habilita transmitter y
 ;receiver, 8bits, interrupciones de transmision y recepcion
 STS UCSR0B, aux
 RET

 /******************************************************************************
 interrupciones
 ******************************************************************************/



 ;Transmite el proximo caracter luego de que el anterior se halla enviado
 handler_trans:
 PUSH temp
 IN temp, SREG
 PUSH temp

 LPM aux, Z+
 CPI aux, 0x00
 BREQ end_handler_trans ;Si se termina el string deja de transmitir
 STS UDR0, aux ;Carga el buffer para transmitir un caracter

 end_handler_trans:
 POP temp
 OUT SREG, temp
 POP temp
 RETI

 ;Recibe el caracter y si es un numero entre 1 y 4 invierte el estado del led correspondiente
 handler_rec:
 PUSH temp
 IN temp, SREG
 PUSH temp

 LDS aux, UDR0 ;Recibe el caracter
 IN estado, LED_PORT
 RCALL ascii_decoder
 EOR estado, temp ;invierte el led seleccionado
 OUT LED_PORT, estado ;Carga el nuevo estado de los leds

 POP temp
 OUT SREG, temp
 POP temp
 RETI

 

 /******************************************************************************
 Recepcion
 ******************************************************************************/

 ;Coloca un 1 en un bit del registro auxiliar en una posicion dependiendo del caracter ascii
 ;para que se prende o apague un led distinto por cada numero
 ;Si el caracter no esta entre 1 y 4 deja el registro con ceros y no invierte ningun led
 ascii_decoder:
 CPI aux, 0x31 ;Si se apreto 1
 LDI temp, (1 << PINLED1)
 BREQ end_decoder

 CPI aux, 0x32 ;Si se apreto 2
 LDI temp, (1 << PINLED2)
 BREQ end_decoder

 CPI aux, 0x33 ;Si se apreto 3
 LDI temp, (1 << PINLED3)
 BREQ end_decoder

 CPI aux, 0x34 ;Si se apreto 4
 LDI temp, (1 << PINLED4)
 BREQ end_decoder

 CLR temp

 end_decoder:
 RET

/******************************************************************************
 Transmision
 ******************************************************************************/

 ;Carga la tabla ROM en el puntero y transmite el primer caracter
 primer_caracter:
 LDI ZH, HIGH(TEXTO<<1)
 LDI ZL, LOW(TEXTO<<1)

 LPM aux, Z+
 STS UDR0, aux ;Carga el buffer para transmitir un caracter


 RET

 ;String que se transmite al terminal serie al inicio del programa
 TEXTO: .db "***Hola Labo de micro*** Escriba 1, 2, 3, o 4 para controlar los LEDs", 0x00
