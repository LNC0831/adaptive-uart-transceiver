<p align="right">
  <strong>English</strong> | <a href="./README.md">中文</a>
</p>

<h1 align="center">Adaptive UART Transceiver</h1>

<p align="center">
  Auto-detect baud rate UART transceiver — supports 9600/19200/38400/57600/115200
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Zynq--7020-blue" alt="Platform">
  <img src="https://img.shields.io/badge/Clock-50MHz-green" alt="Clock">
  <img src="https://img.shields.io/badge/Language-Verilog-orange" alt="Language">
  <img src="https://img.shields.io/badge/License-MIT-yellow" alt="License">
</p>

---

> **This project was built end-to-end with [SynthPilot](https://synthpilot.dev)** — from RTL coding, simulation, synthesis, implementation to bitstream generation, entirely delivered through an AI + MCP automated toolchain.
>
> 🔗 Learn more: [synthpilot.dev](https://synthpilot.dev)

---

## Features

- **Auto Baud Detection** — Minimum pulse width tracking + ±4% tolerance matching, locks after 3 consecutive confirmations
- **5 Standard Baud Rates** — 9600 / 19200 / 38400 / 57600 / 115200
- **16x Oversampling** — Mid-point sampling for noise immunity
- **Loopback Verification** — RX data echoed to TX automatically
- **LED Status Indicators** — Locked / RX activity / TX activity / Frame error
- **Minimal Resource Usage** — 176 LUTs / 155 FFs (0.33% of xc7z020)

## Architecture

```
uart_top
├── auto_baud_detect   Pulse measurement → baud matching → lock
├── baud_gen (×2)      Configurable 16x oversampling divider (RX/TX)
├── uart_rx            8N1 receiver, double-FF sync, mid-point sampling
└── uart_tx            8N1 transmitter, LSB first
```

## File Structure

```
├── rtl/
│   ├── auto_baud_detect.v    Auto baud rate detection
│   ├── baud_gen.v            Baud rate clock divider
│   ├── uart_rx.v             UART receiver
│   ├── uart_tx.v             UART transmitter
│   └── uart_top.v            Top module with loopback
├── sim/
│   └── uart_tb.v             Testbench (6 groups, 14 tests)
├── constrs/
│   └── uart_pins.xdc         Pin & timing constraints (PYNQ-Z2)
└── LICENSE
```

## Design Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| CLK_FREQ | 50 MHz | System clock |
| Oversampling | 16x | Standard UART sampling |
| Detection Tolerance | ±4% | Baud rate matching window |
| Lock Threshold | 3 | Consecutive matches required |
| DIV (115200) | 27 | 50M / 115200 / 16 |
| DIV (9600) | 325 | 50M / 9600 / 16 |

## Implementation Results

| Metric | Value |
|--------|-------|
| Setup WNS | +7.288 ns |
| Hold WHS | +0.199 ns |
| LUT / FF | 176 / 155 |
| Power | 0.107 W |
| Target Device | xc7z020clg400-2 |

## Simulation Coverage

| Group | Description | Result |
|-------|-------------|--------|
| G1 | 115200 baud detection | ✅ |
| G2 | 115200 loopback echo (0xA5, 0x3C, 0xFF) | ✅ |
| G3 | Reset + 9600 re-detection | ✅ |
| G4 | Edge cases (0x00, 0xFF, 0xAA) | ✅ |
| G5 | Reset + 38400 detection | ✅ |
| G6 | Frame error detection & recovery | ✅ |

## Usage

1. Create a Vivado project targeting `xc7z020clg400-2`
2. Add all source files from `rtl/`, set `uart_top` as top module
3. Add `constrs/uart_pins.xdc` (modify pin assignments for your board)
4. Add `sim/uart_tb.v` to the simulation fileset
5. Run simulation → synthesis → implementation → generate bitstream

## License

[MIT](./LICENSE)
