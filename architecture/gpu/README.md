# FPGA Graphics Processing Unit

**Technologies:** Verilog · FPGA · Quartus · ModelSim

[Back to portfolio](../../README.md)

## Overview

Custom GPU for Terasic DE2i-150 with parallel rasterization, texture mapping, lighting, depth buffering and external SSRAM framebuffer.

## Technical scope

V5.17 benchmark configuration: 60 MHz GPU clock, 110 MHz SSRAM interface, 16 raster lanes, 800 × 600 RGB332, Z9. Supplied verification records are available; no new hardware tests were performed.

## Hardware and presentation

![Original hardware setup photograph](_Documenta%C3%A7%C3%A3o/_Imagens/_Originais/_Imagens_Bancada/_Montagem_do_Sistema.jpeg)

![Processed presentation image](_Documenta%C3%A7%C3%A3o/_Imagens/_Reestilizadas/V5.17_Apresentacao/20_Brumavela_Panorama.png)

The second image is a processed presentation image; original photos are preserved separately.

## Browse the implementation

- [RTL source](source/rtl)
- [Verification suite](source/verification)
- [Recorded test and synthesis results](source/RESULTADOS)
- [Quartus project](source/_GPU.qpf)
- [FPGA programming files](source/GRAVACAO_FPGA)
- [Build and verification scripts](source/scripts)
- [Benchmark assets](source/benchmark)

### Recorded verification

The published V5.17 results include 42 individual testbench status files with identical PASS content, plus Quartus and timing status reports. The historical aggregate simulation status reflects the initial run, while the separate animation-only status records its subsequent successful rerun. These are existing results, not a fresh simulation performed during the portfolio redesign.

## Project materials

- [Projeto e Implementação de uma GPU em FPGA.pdf](_Documenta%C3%A7%C3%A3o/Projeto%20e%20Implementa%C3%A7%C3%A3o%20de%20uma%20GPU%20em%20FPGA.pdf)
- [_Apendice_A_Relatorio_Tecnico.pdf](_Documenta%C3%A7%C3%A3o/_Apendice_A_Relatorio_Tecnico.pdf)
- [_Presentation_V02.pdf](_Apresenta%C3%A7%C3%A3o/_Presentation_V02.pdf)
- [SSRAM_Framebuffer_System.pdf](_Arquitetura/SSRAM_Framebuffer_System.pdf)
- [_Asset_System .pdf](_Arquitetura/_Asset_System%20.pdf)
- [_DE2i150_GPU_Top.pdf](_Arquitetura/_DE2i150_GPU_Top.pdf)
- [_GPU.pdf](_Arquitetura/_GPU.pdf)
- [_Archive.rar](_Projeto/_Arquivos_de_Projeto_e_Vers%C3%B5es/_Archive.rar)
- [_Bins_e_Sofs.rar](_Projeto/_Arquivos_de_Projeto_e_Vers%C3%B5es/_Bins_e_Sofs.rar)
- [_Revisão_Final_Aprovada.rar](_Projeto/_Arquivos_de_Projeto_e_Vers%C3%B5es/_Revis%C3%A3o_Final_Aprovada.rar)

Original project-relative layout is preserved. Archived source may require Git LFS. See [source import verification](../../SOURCE_IMPORT.md) for import provenance and limitations.

## Validation and attribution

This page summarizes available project materials, not a new test or certification report. Consult original project documentation for academic contributions and third-party notices. No blanket license is asserted.
