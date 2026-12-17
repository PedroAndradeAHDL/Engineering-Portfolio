`timescale 1ns/1ps
// V5.3.2-21 - selecao de luz DIRECIONAL por modelo.
// Face_Lighting usa produto N dot L, sem atenuacao por distancia:
// light_x/y/z sao componentes Q16.16 de uma direcao unitária.
// Para os cinco modelos de interesse, vetores foram avaliados a partir
// de areas, normais e visibilidade de faces reais no OBJ do usuario.
module Model_Light_Direction
(
    input [4:0] model_id,
    input signed [31:0] default_x,
    input signed [31:0] default_y,
    input signed [31:0] default_z,
    output reg signed [31:0] out_x,
    output reg signed [31:0] out_y,
    output reg signed [31:0] out_z
);
    always @(*)
    begin
        out_x = default_x;
        out_y = default_y;
        out_z = default_z;
        case (model_id)
            5'd10: // UNIFEI: acima/frente das duas alas e do vidro
            begin
                out_x = 32'sd0;
                out_y = 32'sd38011;
                out_z = -32'sd53387;
            end
            5'd11: // Pior Que E: frente alta com leve incidencia lateral
            begin
                out_x = 32'sd9830;
                out_y = 32'sd39281;
                out_z = -32'sd51530;
            end
            5'd12: // Xadrez: zenital conservado
            begin
                out_x = 32'sd0;
                out_y = 32'sd65536;
                out_z = 32'sd0;
            end
            5'd13: // Hello Kitty: face e topo equilibrados
            begin
                out_x = 32'sd3277;
                out_y = 32'sd38011;
                out_z = -32'sd53286;
            end
            5'd14: // Pato: topo/cabeca e bico, reduz sombra no pescoco
            begin
                out_x = 32'sd13107;
                out_y = 32'sd48169;
                out_z = -32'sd42461;
            end
            5'd15: // Jensen: ilumina o cabelo cinza e a jaqueta preta
            begin
                out_x = 32'sd3277;
                out_y = 32'sd38011;
                out_z = -32'sd53286;
            end
            5'd19, 5'd20: // Brumavela: sol existente preservado
            begin
                out_x = 32'sd24576;
                out_y = 32'sd49152;
                out_z = -32'sd32768;
            end
            5'd21, 5'd22, 5'd23:
            begin
                out_x = -32'sd21639;
                out_y = 32'sd44589;
                out_z = -32'sd42622;
            end
            default:
            begin
                out_x = default_x;
                out_y = default_y;
                out_z = default_z;
            end
        endcase
    end
endmodule
