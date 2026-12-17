module SignedDigitAdder32(
    input  wire [31:0] A,
    input  wire [31:0] B,
    output wire [31:0] S
);

    // Vetor de dígitos (2 bits por dígito = 64 bits)
    wire [63:0] D;

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1)
        begin : GEN_CELLS
            SignedDigitAdderCell u_cell (
                .A(A[i]),
                .B(B[i]),
                .D(D[i*2 +: 2])
            );
        end
    endgenerate

    // Converte do sistema redundante (-1, 0, +1) pra binário padrão
    assign S = signed_digit_to_binary(D);

    function [31:0] signed_digit_to_binary;
        input [63:0] D;
        integer j;
        reg signed [32:0] temp;
        reg [1:0] dig;
        begin
            temp = 0;
            for (j = 0; j < 32; j = j + 1) begin
                dig = D[j*2 +: 2];
                case (dig)
                    2'b01: temp = temp + (1 <<< j); // +1
                    2'b10: temp = temp - (1 <<< j); // -1
                    default: temp = temp;
                endcase
            end
            signed_digit_to_binary = temp[31:0];
        end
    endfunction

endmodule


//--------------------------------------------------
// Célula básica sem carry propagation
//--------------------------------------------------
module SignedDigitAdderCell(
    input wire A,
    input wire B,
    output reg [1:0] D
);
    always @(*) begin
        case ({A,B})
            2'b00: D = 2'b00; // 0 + 0 = 0
            2'b01: D = 2'b01; // 0 + 1 = +1
            2'b10: D = 2'b01; // 1 + 0 = +1
            2'b11: D = 2'b10; // 1 + 1 = -1
            default: D = 2'b00;
        endcase
    end
endmodule
