`timescale 1ns/1ps
// SW16: two-flop synchronization, then latch once per reset.
module Boot_Mode_Select
(
    input clk, input rst_n, input sw16_async,
    output reg benchmark_mode, output reg mode_valid
);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg mode_meta;
    reg mode_sync;
    reg [2:0] settle;
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            mode_meta <= 0; mode_sync <= 0; settle <= 0;
            benchmark_mode <= 0; mode_valid <= 0;
        end
        else
        begin
            mode_meta <= sw16_async;
            mode_sync <= mode_meta;
            if (!mode_valid)
            begin
                if (settle == 3'd7)
                begin
                    benchmark_mode <= mode_sync;
                    mode_valid <= 1;
                end
                else settle <= settle + 1'b1;
            end
        end
    end
endmodule
