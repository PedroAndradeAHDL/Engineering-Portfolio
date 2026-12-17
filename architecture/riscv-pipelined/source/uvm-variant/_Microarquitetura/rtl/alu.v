module alu
(
    input [31:0] a,
    input [31:0] b,
    input [2:0] op,

    output reg [31:0] out,
    output reg zero                 //  é 1 se o resultado for 0
);

    always@(*)
        begin
            out = 32'b0;

            case(op)
                3'b000: out = a + b;
                3'b001: out = a + (~b + 1);
                3'b010: out = a & b;
                3'b011: out = a | b;
                3'b100: out = ($signed(a) < $signed(b)) ? 32'b1 : 32'b0;
                3'b101: out = b;        // by-pass de B 
            endcase 

            if(out != 32'b0) zero = 0;
            else zero = 1;
        end

endmodule 