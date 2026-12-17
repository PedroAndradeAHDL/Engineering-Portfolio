// módulo de pós-processamento do divisor SRT Radix-4. Ele recebe o quociente e o resto calculados pelo srt_radix4_div_seq e prepara o resultado final Q16.16.
// arredondamento, aplicar o sinal, detectar overflow e saturar, detectar resultados inexatos

module fixed_point_division 
    #(
        parameter integer WIDTH = 32,
        parameter integer FRAC_BITS = 16,
        parameter integer ROUND_NEAREST_EVEN = 0,
        parameter integer SATURATE = 0
    )(
        input  wire [WIDTH+FRAC_BITS-1:0] quotient_mag,
        input  wire [WIDTH-1:0]           remainder_mag,
        input  wire [WIDTH-1:0]           divisor_mag,
        input  wire                       quotient_negative,
        input  wire                       div_by_zero,

        output wire signed [WIDTH-1:0]    result,
        output wire                       overflow,
        output wire                       inexact
    );

        localparam integer NUM_W = WIDTH + FRAC_BITS;

        wire [WIDTH:0] rem_twice = {1'b0,remainder_mag} << 1;
        wire [WIDTH:0] divisor_extended = {1'b0,divisor_mag};
        wire round_up = ROUND_NEAREST_EVEN && !div_by_zero &&
            ((rem_twice > divisor_extended) ||
            ((rem_twice == divisor_extended) && quotient_mag[0]));

        wire [NUM_W:0] rounded_mag = {1'b0, quotient_mag} + round_up;
        wire [NUM_W:0] max_pos =
            {{(NUM_W+1-WIDTH){1'b0}}, {1'b0,{(WIDTH-1){1'b1}}}};
        wire [NUM_W:0] max_neg_mag =
            {{(NUM_W+1-WIDTH){1'b0}}, {1'b1,{(WIDTH-1){1'b0}}}};
        wire [NUM_W:0] allowed_mag = quotient_negative ? max_neg_mag : max_pos;

        assign overflow = !div_by_zero && (rounded_mag > allowed_mag);
        assign inexact = !div_by_zero && (remainder_mag != {WIDTH{1'b0}});

        wire [WIDTH-1:0] low_mag = rounded_mag[WIDTH-1:0];
        wire [WIDTH-1:0] wrapped = quotient_negative ? (~low_mag + 1'b1) : low_mag;
        wire [WIDTH-1:0] saturated = quotient_negative ?
            {1'b1,{(WIDTH-1){1'b0}}} : {1'b0,{(WIDTH-1){1'b1}}};

        assign result = div_by_zero ? {WIDTH{1'b0}} :
                        ((SATURATE && overflow) ? saturated : wrapped);
endmodule
