`timescale 1ns/1ps
// SW are not debounced in hardware. Require a stable synchronized vector.
module Control_Switch_Sync
    #(
        parameter integer STABLE_CYCLES = 500000 // 10 ms @ 50 MHz
    )
    (
        input clk,
        input rst,
        input [1:0] switches,
        output reg [1:0] stable
    );
        localparam integer WIDTH = STABLE_CYCLES < 2 ? 1 : $clog2(STABLE_CYCLES);
        reg [1:0] meta, synced, candidate;
        reg [WIDTH-1:0] count;
        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        meta <= 0;
                        synced <= 0;
                        candidate <= 0;
                        stable <= 0;
                        count <= 0;
                    end
                else
                    begin
                        meta <= switches;
                        synced <= meta;
                        if (synced != candidate)
                            begin
                                candidate <= synced;
                                count <= 0;
                            end
                        else if (candidate != stable)
                            begin
                                if (count == STABLE_CYCLES - 1)
                                    begin
                                        stable <= candidate;
                                        count <= 0;
                                    end
                                else
                                    count <= count + 1'b1;
                            end
                        else
                            count <= 0;
                    end
            end
endmodule
