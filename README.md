# Pedro Andrade | Engineering Portfolio

Engineering projects in computer architecture, digital hardware, embedded systems, electronics, communications and software development.

**Federal University of Itajubá (UNIFEI)** · Verilog / SystemVerilog · FPGA · C · Python · KiCad

## Featured projects

### [FPGA Graphics Processing Unit](architecture/gpu/README.md)

Parallel graphics pipeline developed for the Terasic DE2i-150, featuring external SSRAM, texture mapping, depth buffering and lighting.

| V5.17 benchmark configuration | Value |
| --- | --- |
| Raster lanes | 16 |
| GPU clock | 60 MHz |
| SSRAM interface clock | 110 MHz |
| Output resolution | 800 × 600 |
| Pixel / depth format | RGB332 / Z9 |

![Original hardware setup photograph](architecture/gpu/_Documenta%C3%A7%C3%A3o/_Imagens/_Originais/_Imagens_Bancada/_Montagem_do_Sistema.jpeg)

![Processed presentation image of the Brumavela scene](architecture/gpu/_Documenta%C3%A7%C3%A3o/_Imagens/_Reestilizadas/V5.17_Apresentacao/20_Brumavela_Panorama.png)

[Technical report](architecture/gpu/_Documenta%C3%A7%C3%A3o/_Apendice_A_Relatorio_Tecnico.pdf) · [Project paper](architecture/gpu/_Documenta%C3%A7%C3%A3o/Projeto%20e%20Implementa%C3%A7%C3%A3o%20de%20uma%20GPU%20em%20FPGA.pdf)

### [Pipelined RISC-V Processor](architecture/riscv-pipelined/README.md)

RV32IMF-oriented pipelined processor with integer and floating-point execution, forwarding, a SystemVerilog golden model and UVM verification.

### [BLDC Inverter Control PCB](electronics/bldc-inverter/README.md)

PCB design and validation for a BLDC motor inverter controller.

### [FPGA Software-Defined Radio](communications/fpga-sdr/README.md)

Signal generation, transmission, reception, modulation and decoding using FPGA logic and analog circuits.

### [ChatVault](software/chatvault/README.md)

Conversation export system designed to preserve ChatGPT text, mathematics and visuals as PDF.

## Project catalog

17 projects organized by engineering domain. Each has an English overview and links to available materials.

### Computer architecture

| Project | Technologies |
| --- | --- |
| [FPGA Graphics Processing Unit](architecture/gpu/README.md) | Verilog · FPGA · Quartus · ModelSim |
| [Pipelined RISC-V Processor](architecture/riscv-pipelined/README.md) | Verilog · SystemVerilog · UVM · Genus |
| [Single-Cycle RISC-V Processor](architecture/riscv-single-cycle/README.md) | Verilog · RTL |
| [MIPS-Inspired Processor](architecture/mips-processor/README.md) | Verilog · Quartus |

### Digital hardware

| Project | Technologies |
| --- | --- |
| [FPGA Fan Speed Controller](digital/fan-controller/README.md) | Verilog · Quartus |
| [Power-On Reset Module](digital/power-on-reset/README.md) | Verilog · FPGA |
| [Experimental Root Adder](digital/root-adder/README.md) | Verilog · Quartus |

### Embedded systems

| Project | Technologies |
| --- | --- |
| [JHD162A LCD Inversion Library](embedded/lcd-inversion/README.md) | C · LCD |
| [FreeRTOS Peripheral Management](embedded/freertos-bluepill/README.md) | C · FreeRTOS · STM32 |
| [STM32 Assembly Fan Control System](embedded/stm32-assembly/README.md) | ARM assembly · Keil · KiCad |

### PCB and electronics

| Project | Technologies |
| --- | --- |
| [PCB Bring-Up and Firmware](electronics/pcb-firmware/README.md) | C · MPLAB · KiCad |
| [Microcontroller PCB Design](electronics/pcb-design/README.md) | KiCad · PCB |
| [BLDC Inverter Control PCB](electronics/bldc-inverter/README.md) | KiCad · Power electronics |

### Communications

| Project | Technologies |
| --- | --- |
| [Industrial 4–20 mA Transceiver](communications/industrial-transceiver/README.md) | C · MPLAB · KiCad |
| [FPGA Software-Defined Radio](communications/fpga-sdr/README.md) | Verilog · FPGA · Analog electronics |

### Software engineering

| Project | Technologies |
| --- | --- |
| [ChatVault](software/chatvault/README.md) | Python · JavaScript · Chromium |
| [UML System Modeling](software/uml-modeling/README.md) | UML · Dia |

## Repository notes

Academic, experimental and independent projects. Original materials may contain Portuguese documentation. Source archives are retained where relevant. Extracted code and editable projects are now browsable directly; see [source import verification](SOURCE_IMPORT.md). Consult original reports for collaborative authorship and third-party rights. No blanket open-source license or new verification result is asserted.

[GitHub profile](https://github.com/PedroAndradeAHDL)
