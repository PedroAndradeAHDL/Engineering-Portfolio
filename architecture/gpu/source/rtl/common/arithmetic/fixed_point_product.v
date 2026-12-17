// módulo responsável por converter o produto de 64 bits gerado pelo Booth em um resultado Q16.16 de 32 bits.
// Ele também possui três funcionalidades adicionais: arredondamento, detecção de overflow e saturação.

module fixed_point_product 
    #(
        parameter integer WIDTH = 32,
        parameter integer FRAC_BITS = 16,
        parameter integer ROUND_NEAREST_EVEN = 0,
        parameter integer SATURATE = 0
    )(
        input  wire signed [2*WIDTH-1:0] full_product,

        output wire signed [WIDTH-1:0] result,
        output wire overflow,
        output wire inexact
    );
        localparam [FRAC_BITS-1:0] HALF = {1'b1, {(FRAC_BITS-1){1'b0}}};
        localparam [WIDTH-1:0] MAX_VAL = {1'b0, {(WIDTH-1){1'b1}}};
        localparam [WIDTH-1:0] MIN_VAL = {1'b1, {(WIDTH-1){1'b0}}};

        wire signed [2*WIDTH-1:0] scaled_floor;
        wire [FRAC_BITS-1:0] fractional;
        wire round_up;
        wire signed [2*WIDTH-1:0] scaled_rounded;

        assign scaled_floor = full_product >>> FRAC_BITS;
        assign fractional = full_product[FRAC_BITS-1:0];
        assign inexact = |fractional;
        assign round_up = (ROUND_NEAREST_EVEN != 0) &&
                        ((fractional > HALF) ||
                        ((fractional == HALF) && scaled_floor[0]));

        assign scaled_rounded = scaled_floor + {{(2*WIDTH-1){1'b0}}, round_up};
        assign overflow = (scaled_rounded[2*WIDTH-1:WIDTH] !=
                        {WIDTH{scaled_rounded[WIDTH-1]}});

        assign result = ((SATURATE != 0) && overflow)
                    ? (scaled_rounded[2*WIDTH-1] ? $signed(MIN_VAL) : $signed(MAX_VAL))
                    : scaled_rounded[WIDTH-1:0];
endmodule
