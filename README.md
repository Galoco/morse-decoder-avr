# Morse decoder in AVR assembly

An ATmega328P (Arduino UNO board) listens to Morse code played as sound, decodes it in real time and sends the text to a PC over the serial port. Written entirely in AVR assembly.

![Demo: a phone app plays Morse, the terminal on the right shows the decoded text](media/demo.jpg)

*Demo video: [media/demo.mp4](media/demo.mp4) (70 s).*

| | |
|---|---|
| **Date** | December 2022 |
| **Course** | Laboratorio de Microprocesadores (86.07), Universidad de Buenos Aires (FIUBA), 2nd semester 2022 |
| **Type** | Final project of the course (individual) |
| **Author** | Galileo Cofone Polack |

## Academic objective

Build a device that interprets a Morse message received as sound (played by a phone or computer app) and shows the decoded message on a computer screen, using the microcontroller's timers, interrupts and serial port programmed in assembly.

## How it works

**Hardware.** A sound-detector module turns audio into logic pulses. While it hears a tone it outputs a 1–2 kHz pulse train, so an RC low-pass filter (τ ≈ 2 ms) with a rectifier diode turns each tone into a clean high level. That signal goes to the input-capture pin (ICP1, PB0); the decoded text leaves through the UART (TXD, PD1) at 9600 baud, 16 MHz clock.

**Firmware.**
- **Pulse timing:** Timer 1 in input-capture mode. Each edge toggles the capture edge (ICES1) and resets the counter, so every capture is the length of a tone or a silence.
- **Self-calibration:** the first 4 dots set the reference dot length (states `FALTA_AJUSTAR → AJUSTANDO → APTO`). After that, durations are classified with the Morse ratios: dash ≈ 3 dots, letter gap ≈ 3 dots, word gap ≈ 7 dots.
- **Decoding:** a state machine (`ESCUCHANDO` / `SILENCIO`) builds each symbol. At the end of a letter the code is looked up in tables in program memory, ordered by symbol length, so it is a direct lookup instead of a linear search. Invalid codes print `*`.
- **End of message:** a Timer 1 overflow interrupt flushes the last letter.

The full explanation, the schematic, the block diagram and the flowcharts are in the report: [docs/report-es.pdf](docs/report-es.pdf) (in Spanish).

## Repository layout

```
src/morse_decoder.asm   final project (decoder)
docs/report-es.pdf      final project report (Spanish)
media/                  demo video and still
labs/                   earlier labs of the same course, also individual
```

## Earlier labs (same course)

| Lab | Topic | Files |
|---|---|---|
| [TP1](labs/tp1-ports) | I/O ports: LED blinking and port handling | `part_a.asm`, `part_b.asm`, report |
| [TP2](labs/tp2-interrupts-eeprom) | External interrupts and EEPROM | `main.asm`, report |
| [TP4](labs/tp4-serial-port) | Serial port (UART) | `main.asm`, report |

## Building

Written for Atmel Studio 7 (AVR assembler) with `m328pdef.inc`. Flash it to an Arduino UNO with avrdude.

## Private materials

Some material stays in a private companion repository (`morse-decoder-avr-private`):

```
morse-decoder-avr-private/
├── videos-originales/        original 4K recordings of the final project, TP2 and TP4 demos
└── proyecto-atmel-studio/    complete Atmel Studio 7 project of the final project (solution, build files)
```

It can be requested by email: **gcofone@fi.uba.ar**.

## About this repository

Claude (Anthropic's AI assistant) may appear in this repository's contributor list because it was used in 2026 to organize the files and prepare them for GitHub. The project work itself was done by the author listed above.

## License

MIT, see [LICENSE](LICENSE).
