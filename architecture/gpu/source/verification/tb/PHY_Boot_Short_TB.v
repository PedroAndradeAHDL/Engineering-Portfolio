`timescale 1ns/1ps
module PHY_Boot_Short_TB;
    wire passed;
    PHY_Boot_Harness #(.FULL(0)) t(.passed(passed));
    initial begin wait(passed); $display("PASS_PHY_SHORT boot_and_patterns"); $stop; end
endmodule
