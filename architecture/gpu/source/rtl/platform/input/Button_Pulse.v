`timescale 1ns/1ps
// KEY: Schmitt trigger on board, active low. Synchronize then generate events.
module Button_Pulse
    #(
        parameter integer REPEAT_ENABLE = 0,
        parameter integer FIRST_CYCLES = 17500000, // 350 ms @ 50 MHz
        parameter integer REPEAT_CYCLES = 6000000 // 120 ms @ 50 MHz
    )
    (
        input clk,
        input rst,
        input button_n,
        output pulse
    );
        reg [2:0] history;
        wire press = history[2] && !history[1];
        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    history <= 3'b111;
                else
                    history <= {history[1:0], button_n};
            end
        generate
            if (REPEAT_ENABLE != 0)
                begin : gen_repeat
                    localparam integer MAX_CYCLES = FIRST_CYCLES > REPEAT_CYCLES ? FIRST_CYCLES : REPEAT_CYCLES;
                    localparam integer WIDTH = MAX_CYCLES < 2 ? 1 : $clog2(MAX_CYCLES);
                    reg [WIDTH-1:0] counter;
                    reg repeated;
                    wire expired = repeated ? counter == REPEAT_CYCLES - 1 : counter == FIRST_CYCLES - 1;
                    assign pulse = press || (!history[1] && !press && expired);
                    always @(posedge clk or negedge rst)
                        begin
                            if (!rst)
                                begin
                                    counter <= 0;
                                    repeated <= 1'b0;
                                end
                            else if (history[1] || press)
                                begin
                                    counter <= 0;
                                    repeated <= 1'b0;
                                end
                            else if (expired)
                                begin
                                    counter <= 0;
                                    repeated <= 1'b1;
                                end
                            else
                                counter <= counter + 1'b1;
                        end
                end
            else
                begin : gen_single
                    assign pulse = press;
                end
        endgenerate
endmodule
