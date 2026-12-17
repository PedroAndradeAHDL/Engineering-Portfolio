module pc_reg
(
    input clk,
    input rst,
    input [31:0] in,
    input PCSrc,

    output reg [31:0] out,
    output reg regReset
);

    always@(posedge clk or negedge rst)
        begin
            //if(!rst) out <= 32'h1000;
            if(!rst) 
                begin
                    out <= 32'h0;
                    regReset <= 1;
                end
            else 
                begin
                    out <= in;

                    if(PCSrc) regReset <= 0;
                    else regReset <= 1;
                end
        end

endmodule