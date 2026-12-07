# 5-Stage Pipelined RV32I SoC — RTL to SkyWater 130nm GDSII

Full-chip RTL-to-GDSII physical implementation of a 32-bit 5-stage pipelined RISC-V (`RV32I`) System-on-Chip targeting the **SkyWater 130nm (`sky130_fd_sc_hd`)** process node using open-source EDA tools (**Verilator**, **Icarus Verilog**, **Yosys**, **OpenROAD**, **Magic**, **Netgen**, and **KLayout** via **LibreLane**).

!a[RV32I SoC Sky130 Routed Layout](docs/rv32i_soc_layout.png)

## Architecture Overview

* **5-Stage RV32I Core (`rtl/core/rv32i_core.v`):** Classic `IF -> ID -> EX -> MEM -> WB` pipeline supporting the RV32I base integer instruction set.
* **Hazard & Forwarding Control:** Dedicated `EX/MEM` and `MEM/WB` data forwarding paths, 1-cycle load-use hazard stall unit, and synchronous pipeline flush logic for taken branches and `JAL`/`JALR` control transfers.
* **Memory & Peripherals (`rtl/peripherals/`, `rtl/top/`):**
  * Byte-addressable Instruction Memory (`IMEM`) ind Data Memory (`DMEM`)
  * Memory-Mapped GPIO Controller (`gpio_mmio`)
  * Behavioral UART Transmitter (`uart_tx`)
* **Verification (`tb/`):** Verified in Icarus Verilog (`iverilog`/`vvp`) and linted with Verilator using bare-metal RISC-V firmware driving MMIO GPIO (`0x41`) and UART serial frames (``"OK"`).

## SkyWater 130nm Post-Route Signoff Summary

| Metric | Result | Notes |
| :--- | :--- | :--- |
| **PDK / Standard Cell Library** | `sky130A` (`sky130_fd_sc_hd`) | 130nm open-source foundry PDK |
| **Standard Cell Count** | 33,960 cells | Core, peripherals, and register-mapped memories |
| **Die Area / Core Area** | 609,315 õm² / 581,908 µm2² | ~780.6 µm x 780.6 µm die footprint (45% target util) |
| **Nominal Setup Slack (`tt_025C_1v80`)** | **+8.814 ns** | Meets 50 MHz (`20.0 ns`) target (~89.4 MHz effective Fmax) |
| **Slow-Corner Setup Slack (`ss_100C_1v60`)** | **-3.288 ns** | ~42.9 MHz Fmax at worst-case 100 C / 1.60 V derating |
| **Worst-Case Hold Slack (All Corners)** | **+0.100 ns** | Clean hold closure across all PVT corners |
| **Magic DRC / Netgen LVS Errors** | **0 / 0** | Clean physical design rule and LVS signoff |

## Repository Structure

```text
constraints/     # SDC timing constraints (50 MHz clock, I/O delays)
docs/            # Routed Sky130 GDSII layout image
librelane/       # LibreLane RTL-to-GDSII flow configuration
rtl/             # Synthesizable Verilog RTL (core, peripherals, top)
signoff/         # Post-route gate-level netlist and metrics.json
tb/              # Self-checking RTL testbenches and firmware stimulus
```

## Quick Simulation

```bash
iverilog -g2012 -o sim_soc rtl/core/*.v rtl/peripherals/*.v rtl/top/*.v tb/tb_rv32i_soc.v
vvp sim_soc
```
