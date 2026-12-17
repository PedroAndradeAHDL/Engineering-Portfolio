`timescale 1ns/1ps
// DE2i-150 U40: Flash paralela x16. FS_ADDR[1] = A0, FS_DQ[15:0] = DQ.
// SOMENTE LEITURA. FLASH e SSRAM compartilham o barramento; CE_N=0 somente
// quando nenhum pedido SSRAM estiver em voo (sequenciado pelo bootloader).
module Flash_Controller
#(parameter integer WAIT_CYCLES = 12,
  parameter integer RESET_LOW_CYCLES = 128,
  parameter integer RESET_RECOVERY_CYCLES = 256,
  parameter integer RELEASE_CYCLES = 0)
(
    input clk,
    input rst_n,
    input req_valid,
    output req_ready,
    input [21:0] req_addr,
    output reg rsp_valid,
    output reg [15:0] rsp_data,
    input [15:0] flash_dq_in,
    output [21:0] flash_word_addr,
    output flash_ce_n,
    output flash_oe_n,
    output flash_we_n,
    output flash_rst_n,
    output flash_wp_n
);
    localparam ST_IDLE = 2'd0, ST_READ = 2'd1, ST_SAMPLE = 2'd2, ST_RELEASE = 2'd3;
    reg [1:0] state;
    reg [21:0] address_reg;
    reg [7:0] wait_count;
    reg [15:0] reset_count;
    reg [15:0] recovery_count;
    // NOR Flash: RESET# deve ficar alto por tRH antes de ativar CE#/OE#.
    // Recuperacao conservadora de 256 ciclos: 4,27 us @ 60 MHz.
    assign req_ready = (state == ST_IDLE) &&
                       (reset_count >= RESET_LOW_CYCLES) &&
                       (recovery_count >= RESET_RECOVERY_CYCLES);
    assign flash_word_addr = address_reg;
    assign flash_ce_n = (state == ST_IDLE || state == ST_RELEASE);
    assign flash_oe_n = (state == ST_IDLE || state == ST_RELEASE);
    assign flash_we_n = 1'b1;
    assign flash_rst_n = (reset_count >= RESET_LOW_CYCLES);
    assign flash_wp_n = 1'b0; // Protecao: RTL nunca apaga nem grava Flash.

    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            state <= ST_IDLE;
            address_reg <= 22'd0;
            wait_count <= 8'd0;
            reset_count <= 16'd0;
            recovery_count <= 16'd0;
            rsp_valid <= 1'b0;
            rsp_data <= 16'd0;
        end
        else
        begin
            rsp_valid <= 1'b0;
            if (reset_count < RESET_LOW_CYCLES)
                reset_count <= reset_count + 1'b1;
            else if (recovery_count < RESET_RECOVERY_CYCLES)
                recovery_count <= recovery_count + 1'b1;
            case (state)
                ST_IDLE:
                begin
                    if (req_valid && req_ready)
                    begin
                        address_reg <= req_addr;
                        wait_count <= 8'd0;
                        state <= ST_READ;
                    end
                end
                ST_READ:
                begin
                    if (wait_count == WAIT_CYCLES - 1)
                        state <= ST_SAMPLE;
                    else
                        wait_count <= wait_count + 1'b1;
                end
                ST_SAMPLE:
                begin
                    rsp_data <= flash_dq_in;
                    if (RELEASE_CYCLES == 0)
                    begin
                        rsp_valid <= 1'b1;
                        state <= ST_IDLE;
                    end
                    else
                    begin
                        wait_count <= 8'd0;
                        state <= ST_RELEASE;
                    end
                end
                ST_RELEASE:
                begin
                    // CE/OE inativos; aguarda liberação física do barramento
                    // antes de autorizar o próximo acesso (inclusive SSRAM).
                    if (wait_count == RELEASE_CYCLES - 1)
                    begin
                        rsp_valid <= 1'b1;
                        state <= ST_IDLE;
                    end
                    else
                        wait_count <= wait_count + 1'b1;
                end
                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule
