`timescale 1ns/1ps
// KEY3 ativo baixo na DE2i-150.
// Toque curto: pulso de 1 ciclo ao SOLTAR (para alternar X/Y).
// Toque longo: apos LONG_PRESS_CYCLES, mantem reset ate SOLTAR.
// Este bloco e resetado SOMENTE pelo PLL, nunca pelo reset que gera.
module Button_ShortLong
    #(
        parameter integer LONG_PRESS_CYCLES = 30000000
    )
    (
        input clk,
        input rst_n,
        input button_n,
        output reg short_pulse,
        output reg long_reset_hold
    );

        localparam integer CW = (LONG_PRESS_CYCLES < 2) ? 1 :
                                $clog2(LONG_PRESS_CYCLES);
        reg [2:0] key_sync;
        reg [CW-1:0] hold_counter;
        reg was_down;
        reg was_long;
        wire key_down = !key_sync[2];

        always @(posedge clk or negedge rst_n)
        begin
            if (!rst_n)
            begin
                key_sync <= 3'b111;
                hold_counter <= {CW{1'b0}};
                was_down <= 1'b0;
                was_long <= 1'b0;
                short_pulse <= 1'b0;
                long_reset_hold <= 1'b0;
            end
            else
            begin
                key_sync <= {key_sync[1:0], button_n};
                short_pulse <= 1'b0;
                was_down <= key_down;
                if (key_down)
                begin
                    if (!was_long)
                    begin
                        if (hold_counter == LONG_PRESS_CYCLES - 1)
                        begin
                            was_long <= 1'b1;
                            long_reset_hold <= 1'b1;
                        end
                        else
                            hold_counter <= hold_counter + 1'b1;
                    end
                end
                else
                begin
                    if (was_down && !was_long)
                        short_pulse <= 1'b1;
                    hold_counter <= {CW{1'b0}};
                    was_long <= 1'b0;
                    long_reset_hold <= 1'b0;
                end
            end
        end
endmodule
