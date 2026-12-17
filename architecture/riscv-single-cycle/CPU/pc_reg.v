module pc_reg
(
    input clk,
    input rst,
    input [31:0] in,

    output reg [31:0] out
);

    always@(posedge clk or negedge rst)
        begin
            if(!rst) out <= 32'h1000;
            else out <= in;
        end

endmodule