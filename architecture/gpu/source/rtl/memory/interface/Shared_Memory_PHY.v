`timescale 1ns/1ps
// V5.4.0. Unico ponto de contato com pinos FS na placa.
// TX: posedge clk (c4); RX: posedge rx_clk (c0) e retiming negedge clk.
// PLL de memoria c1=100 MHz fase 8,5 ns; legado local usa negedge clk.
// Sem mux, decode de FSM ou fan-out de cache DEPOIS dos FFs de TX/RX.
module Shared_Memory_PHY
#(parameter integer INDEPENDENT_RX=0)
(
    input clk, input rst_n, input rx_clk,
    input [18:0] s_addr,
    input [1:0] s_ce_n,
    input [3:0] s_be_n,
    input s_oe_n, s_we_n, s_adsc_n, s_adsp_n, s_adv_n, s_gw_n,
    input [31:0] s_wdata,
    input s_drive,
    output reg [31:0] rdata,
    input [21:0] f_addr,
    input f_ce_n, f_oe_n, f_rst_n,
    output overlap,
    output reg [26:1] FS_ADDR,
    inout [31:0] FS_DQ,
    output reg [3:0] SSRAM_BE,
    output reg SSRAM0_CE_N, SSRAM1_CE_N,
    output reg SSRAM_OE_N, SSRAM_WE_N,
    output reg SSRAM_ADSC_N, SSRAM_ADSP_N, SSRAM_ADV_N, SSRAM_GW_N,
    output reg FL_CE_N, FL_OE_N, FL_RST_N,
    output FL_WE_N, FL_WP_N
);
    reg [31:0] tx_data;
    reg tx_drive;
    assign FS_DQ = tx_drive ? tx_data : 32'bz;
    assign FL_WE_N = 1'b1;
    assign FL_WP_N = 1'b0;
    assign overlap = !f_ce_n && (s_ce_n != 2'b11 || s_drive);

    // Deliberadamente sem reset/enable: FF de captura direto no IO.
    // rdata so possui significado quando o controlador publica rsp_valid.
    // Nenhum outro consumidor deve amostrar FS_DQ fisicamente.
    generate
        if (INDEPENDENT_RX != 0)
            begin : g_independent_rx
                reg [31:0] rx_pad_data;
                // Captura diretamente no IOE; fase RX da mesma PLL da SSRAM.
                always @(posedge rx_clk)
                    rx_pad_data <= FS_DQ;
                // Transferencia entre fases RELACIONADAS, analisada pelo STA.
                // RX +7.5 ns -> TX negedge +15 ns -> TX posedge +20 ns.
                always @(negedge clk)
                    rdata <= rx_pad_data;
            end
        else
            begin : g_legacy_rx
                always @(negedge clk)
                    rdata <= FS_DQ;
            end
    endgenerate

    always @(posedge clk or negedge rst_n)
        begin
            if (!rst_n)
                begin
                    FS_ADDR <= 26'd0;
                    tx_data <= 32'd0;
                    tx_drive <= 1'b0;
                    SSRAM_BE <= 4'hF;
                    {SSRAM1_CE_N,SSRAM0_CE_N} <= 2'b11;
                    SSRAM_OE_N <= 1'b1;
                    SSRAM_WE_N <= 1'b1;
                    SSRAM_ADSC_N <= 1'b0;
                    SSRAM_ADSP_N <= 1'b1;
                    SSRAM_ADV_N <= 1'b1;
                    SSRAM_GW_N <= 1'b1;
                    FL_CE_N <= 1'b1;
                    FL_OE_N <= 1'b1;
                    FL_RST_N <= 1'b0;
                end
            else
                begin
                    // MUX antes do FF; Flash x16 usa FS_ADDR[22:1], SRAM x32 [20:2].
                    FS_ADDR <= !f_ce_n ? {4'd0,f_addr} : {6'd0,s_addr,1'b0};
                    tx_data <= s_wdata;
                    FL_RST_N <= f_rst_n;
                    // Default seguro tambem em caso de erro de arbitragem.
                    tx_drive <= 1'b0;
                    SSRAM_BE <= 4'hF;
                    {SSRAM1_CE_N,SSRAM0_CE_N} <= 2'b11;
                    SSRAM_OE_N <= 1'b1;
                    SSRAM_WE_N <= 1'b1;
                    SSRAM_ADSC_N <= 1'b0;
                    SSRAM_ADSP_N <= 1'b1;
                    SSRAM_ADV_N <= 1'b1;
                    SSRAM_GW_N <= 1'b1;
                    FL_CE_N <= 1'b1;
                    FL_OE_N <= 1'b1;
                    if (!overlap)
                        begin
                            if (!f_ce_n)
                                begin
                                    FL_CE_N <= 1'b0;
                                    FL_OE_N <= f_oe_n;
                                end
                            else
                                begin
                                    tx_drive <= s_drive;
                                    SSRAM_BE <= s_be_n;
                                    {SSRAM1_CE_N,SSRAM0_CE_N} <= s_ce_n;
                                    SSRAM_OE_N <= s_oe_n;
                                    SSRAM_WE_N <= s_we_n;
                                    SSRAM_ADSC_N <= s_adsc_n;
                                    SSRAM_ADSP_N <= s_adsp_n;
                                    SSRAM_ADV_N <= s_adv_n;
                                    SSRAM_GW_N <= s_gw_n;
                                end
                        end
                end
        end
endmodule
