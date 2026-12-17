module reg_32
#(
    parameter N = 32
)
(
    input clk,
    input rst,

    input  [N-1:0] D,
    output reg [N-1:0] Out
);

    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            Out <= {N{1'b0}};
        end
        else
        begin
            Out <= D;
        end
    end

endmodule