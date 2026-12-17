`timescale 1ns/1ps
module PHY_Boot_Full_TB;
    wire passed;
    PHY_Boot_Harness #(.FULL(1)) t(.passed(passed));
    initial begin wait(passed); $display("PASS_PHY_FULL boot_768282_words_and_patterns"); $stop; end
endmodule
