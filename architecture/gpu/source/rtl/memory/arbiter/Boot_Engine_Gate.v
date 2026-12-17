`timescale 1ns/1ps
// V5: bloqueia apenas a apresentacao de novos pedidos do engine ao arbitro.
// O engine conserva seu valid e recebe ready=0 ate a liberacao.
// 00: liberar depois de boot_done_MEM; 01: original; 10: depois do indice 512;
// 11: depois do indice 448. A condicao de liberacao e monotona.
module Boot_Engine_Gate
(
    input [1:0] mode,
    input boot_done_mem,
    input [19:0] words_copied,
    input engine_valid,
    output engine_valid_to_arb,
    output engine_blocked
);
    reg hold_engine;
    always @(*)
    begin
        case (mode)
            2'b00: hold_engine = !boot_done_mem;
            2'b01: hold_engine = 1'b0;
            2'b10: hold_engine = (words_copied < 20'd512);
            default: hold_engine = (words_copied < 20'd448);
        endcase
    end
    assign engine_valid_to_arb = engine_valid && !hold_engine;
    assign engine_blocked = engine_valid && hold_engine;
endmodule
