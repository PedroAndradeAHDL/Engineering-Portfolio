`timescale 1ns/1ps
// Sem dither ou correcao gamma. Expansao por replicacao dos MSBs.
// DAC ADV7123 da DE2i-150 recebe 8 bits por canal.
module VGA_RGB332_Adapter
    (
        input [7:0] rgb332,
        input hsync,
        input vsync,
        input pixel_clk,
        output [7:0] VGA_R,
        output [7:0] VGA_G,
        output [7:0] VGA_B,
        output VGA_CLK,
        output VGA_HS,
        output VGA_VS,
        output VGA_BLANK_N,
        output VGA_SYNC_N
    );
        assign VGA_R = {rgb332[7:5], rgb332[7:5], rgb332[7:6]};
        assign VGA_G = {rgb332[4:2], rgb332[4:2], rgb332[4:3]};
        assign VGA_B = {4{rgb332[1:0]}};
        // Entrada pixel_clk agora vem da saida c3 (40 MHz, 180 graus)
        // da PLL, evitando inversor em malha de clock da FPGA.
        assign VGA_CLK = pixel_clk;
        assign VGA_HS = hsync;
        assign VGA_VS = vsync;
        // H/V sync em conectores dedicados. SYNC_N=1 desabilita sync-on-green.
        // RGB ja e zero no blanking produzido pelos controladores de video.
        assign VGA_BLANK_N = 1'b1;
        assign VGA_SYNC_N = 1'b1;
endmodule
