`timescale 1ns/1ps
// Adapta pulso externo de start (um ciclo) para start_level (tres ciclos).
// Necessario ao reiniciar Scene_Controller: no ST_FINISHED,
// primeiro pulso leva a ST_IDLE; o nivel seguinte inicia o proximo giro.
module Scene_Start_Stretch
    (
        input clk,
        input rst,
        input start_pulse,
        output start_level
    );
        reg [1:0] remain;
        assign start_level = start_pulse || (remain != 2'd0);
        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        remain <= 2'd0;
                    end
                else if (start_pulse)
                    begin
                        remain <= 2'd2;
                    end
                else if (remain != 2'd0)
                    begin
                        remain <= remain - 2'd1;
                    end
            end
endmodule
