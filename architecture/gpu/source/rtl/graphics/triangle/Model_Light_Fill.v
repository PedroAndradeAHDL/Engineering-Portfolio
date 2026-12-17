`timescale 1ns/1ps
// Luz de preenchimento para os quatro personagens; RGB332 perde detalhes em
// intensidades baixas. Q0.16: 0.625 + 0.375 * I, saturado em 1.0.
// Nenhum multiplicador novo, sem modificar a luz dos demais modelos.
module Model_Light_Fill
(
    input [4:0] model_id,
    input [16:0] intensity_in,
    output reg [16:0] intensity_out
);
    always @(*)
    begin
        intensity_out = intensity_in;
        case (model_id)
            5'd11, 5'd13, 5'd14, 5'd15, 5'd21, 5'd22, 5'd23:
            begin
                if (intensity_in >= 17'h10000)
                    intensity_out = 17'h10000;
                else
                    intensity_out = 17'd40960 + (intensity_in >> 2) + (intensity_in >> 3);
            end
            default: intensity_out = intensity_in;
        endcase
    end
endmodule
