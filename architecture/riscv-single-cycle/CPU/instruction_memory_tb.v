`timescale 1ns/1ps
module instruction_memory_tb();

    reg [31:0] addr;

    wire [31:0] data;

    instruction_memory DUT
        (
            .addr(addr),

            .data(data)
        );

    initial 
        begin
            addr = 0;
            #50;
            $stop;
        end

    always #5 addr = addr + 4;
    
endmodule 