module register_file
(
    input clk,
    input we3,
    input [4:0] a1,
    input [4:0] a2,
    input [4:0] a3,
    input [31:0] wd3,

    output [31:0] rd1,
    output [31:0] rd2
);

    // banco de registro
    reg [31:0] register [0:31];

    // sem emprego de tratamento do datahazard de RAW
    assign rd1 = (a1 == 0) ? 32'b0 : register[a1];
    assign rd2 = (a2 == 0) ? 32'b0 : register[a2];

    always@(negedge clk)
        begin
            if (we3 && a3 != 0) register[a3] <= wd3;
        end

endmodule