module sign_extender
(
    input [24:0] in,
    input [1:0] typeMount,

    output reg [31:0] out
);

    always@(*)
        begin
            case(typeMount)
                2'b00: out = {{20{in[24]}}, in[24:13]};
                2'b01: out = {{20{in[24]}}, in[24:18], in[4:0]};
                2'b10: out = {{20{in[24]}}, in[0], in[23:18], in[4:1], 1'b0};
                2'b11: out = {in[24:5], 12'b0};              // montagem tipo U-type
                default: out = 32'b0;
            endcase
        end

endmodule 