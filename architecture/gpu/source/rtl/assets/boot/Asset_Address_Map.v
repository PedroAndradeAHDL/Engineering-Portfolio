`timescale 1ns/1ps
// V5.2.9: mapa unico de enderecos de assets (offsets logicos x32 do GPUA).
// SSRAM U35: [0x20000..0x7FFFF]; SSRAM U46: [0xA0000..0xFFFFF].
// Framebuffers ocupam apenas os enderecos baixos de cada chip e sao intocados.
// NAO alterar sem atualizar GERAR_ASSETS_V529_19_MODELOS.py e a auditoria.
module Asset_Address_Map
(
    input [19:0] logical_word,
    output [19:0] physical_word,
    output valid
);
    localparam [19:0] FIRST_BANK_WORDS = 20'h60000;
    localparam [19:0] MAX_LOGICAL_WORDS = 20'hC0000;
    assign valid = (logical_word < MAX_LOGICAL_WORDS);
    assign physical_word = (logical_word < FIRST_BANK_WORDS) ?
                           (20'h20000 + logical_word) :
                           (20'hA0000 + logical_word - FIRST_BANK_WORDS);
endmodule
