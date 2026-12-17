module adder_32bit (
    input  [31:0] A,
    input  [31:0] B,
    input         Cin,
    output [31:0] Sum,
    output        Cout
);

    wire [31:0] carry; // vetores de carry intermediários

    // Primeiro bit
    full_adder FA0 (
        .A(A[0]),
        .B(B[0]),
        .Cin(Cin),
        .Sum(Sum[0]),
        .Cout(carry[0])
    );

    // Restante dos bits
    genvar i;
    generate
        for (i = 1; i < 32; i = i + 1) begin : FA_LOOP
            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(carry[i-1]),
                .Sum(Sum[i]),
                .Cout(carry[i])
            );
        end
    endgenerate

    assign Cout = carry[31];

endmodule
