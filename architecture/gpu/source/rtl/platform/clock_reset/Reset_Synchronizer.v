`timescale 1ns/1ps
// Assercao assincrona e desasseracao sincronizada em 3 flip-flops.
module Reset_Synchronizer
    (
        input clk,
        input rst_n_async,
        output rst_n
    );
        (* preserve *) reg [2:0] sync_ff;
        assign rst_n = sync_ff[2];
        always @(posedge clk or negedge rst_n_async)
            begin
                if (!rst_n_async)
                    begin
                        sync_ff <= 3'b000;
                    end
                else
                    begin
                        sync_ff <= {sync_ff[1:0], 1'b1};
                    end
            end
endmodule
