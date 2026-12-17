// V08.4: multiplicador independente, uma amostra por clock.
// Preserva EXATAMENTE a formatacao legacy (round-to-even/overflow/saturate).
module mul_q_fixed_parallel #(
    parameter integer WIDTH = 32,
    parameter integer FRAC_BITS = 16,
    parameter integer ROUND_NEAREST_EVEN = 0,
    parameter integer SATURATE = 0
)(
    input clk,
    input rst,
    input start,
    input signed [WIDTH-1:0] a,
    input signed [WIDTH-1:0] b,
    output busy,
    output done,
    output signed [WIDTH-1:0] result,
    output signed [2*WIDTH-1:0] full_product,
    output overflow,
    output inexact
);
    mul_full_parallel #(.WIDTH(WIDTH)) u_product (
        .clk(clk), .rst(rst), .start(start), .a(a), .b(b),
        .full_product(full_product), .done(done), .busy(busy)
    );
    fixed_point_product #(
        .WIDTH(WIDTH), .FRAC_BITS(FRAC_BITS),
        .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN), .SATURATE(SATURATE)
    ) u_format (
        .full_product(full_product), .result(result),
        .overflow(overflow), .inexact(inexact)
    );
endmodule
