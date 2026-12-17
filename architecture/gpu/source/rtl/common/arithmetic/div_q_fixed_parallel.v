// V08.4 — Divisao unsigned restoring DESENROLADA E PIPELINADA.
// Cada instancia e fisicamente independente. Nao ha ALU de divisao
// reutilizada em varias rodadas. Sao 12 estagios de 4 bits para Q16.16
// de 32 bits (48 bits totais de quociente), com sinais e resto exatos.
// ACEITA um novo start a cada clock (latencia STAGES clocks de pipeline).
module div_q_fixed_parallel #(
    parameter integer WIDTH = 32,
    parameter integer FRAC_BITS = 16,
    parameter integer ROUND_NEAREST_EVEN = 0,
    parameter integer SATURATE = 0,
    parameter integer BITS_PER_STAGE = 4,
    // Optional caller-proven bound: the first SKIP_MSB_BITS of initial_num
    // form a prefix strictly smaller than abs(b), for every accepted b!=0.
    // Default zero keeps the fully generic division unchanged.
    parameter integer SKIP_MSB_BITS = 0
)(
    input clk,
    input rst,
    input start,
    input signed [WIDTH-1:0] a,
    input signed [WIDTH-1:0] b,
    output busy,
    output done,
    output signed [WIDTH-1:0] result,
    output div_by_zero,
    output overflow,
    output inexact,
    output [WIDTH+FRAC_BITS-1:0] quotient_mag,
    output [WIDTH-1:0] remainder_mag
);
    localparam integer N = WIDTH+FRAC_BITS;
    localparam integer STAGES = (N-SKIP_MSB_BITS+BITS_PER_STAGE-1)/BITS_PER_STAGE;
    wire [WIDTH-1:0] a_abs = a[WIDTH-1] ? (~a + 1'b1) : a;
    wire [WIDTH-1:0] b_abs = b[WIDTH-1] ? (~b + 1'b1) : b;
    wire [N-1:0] initial_num = {a_abs,{FRAC_BITS{1'b0}}};
    wire initial_negative = a[WIDTH-1] ^ b[WIDTH-1];
    wire initial_zero = b_abs == {WIDTH{1'b0}};

    reg [N-1:0] num_pipe [0:STAGES];
    reg [N-1:0] quot_pipe [0:STAGES];
    reg [WIDTH:0] rem_pipe [0:STAGES];
    reg [WIDTH-1:0] div_pipe [0:STAGES];
    reg neg_pipe [0:STAGES];
    reg zero_pipe [0:STAGES];
    reg [STAGES:0] valid_pipe;

    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            valid_pipe[0] <= 0;
            num_pipe[0] <= 0;
            quot_pipe[0] <= 0;
            rem_pipe[0] <= 0;
            div_pipe[0] <= 0;
            neg_pipe[0] <= 0;
            zero_pipe[0] <= 0;
        end
        else
        begin
            valid_pipe[0] <= start;
            if (start)
            begin
                num_pipe[0] <= initial_num;
                quot_pipe[0] <= 0;
                rem_pipe[0] <= initial_num >> (N-SKIP_MSB_BITS);
                div_pipe[0] <= initial_zero ? {{(WIDTH-1){1'b0}},1'b1} : b_abs;
                neg_pipe[0] <= initial_negative;
                zero_pipe[0] <= initial_zero;
            end
        end
    end

    genvar s,k;
    generate
        for (s=0; s<STAGES; s=s+1)
        begin : Gen_Stage
            wire [WIDTH:0] r [0:BITS_PER_STAGE];
            wire [N-1:0] q [0:BITS_PER_STAGE];
            assign r[0] = rem_pipe[s];
            assign q[0] = quot_pipe[s];
            for (k=0; k<BITS_PER_STAGE; k=k+1)
            begin : Gen_Bit
                // LSB dos grupos incompletos permanece inativo (generico).
                if ((s*BITS_PER_STAGE+k+SKIP_MSB_BITS) < N)
                begin : Gen_Active
                    localparam integer BIT_INDEX = N-1-SKIP_MSB_BITS-(s*BITS_PER_STAGE+k);
                    wire [WIDTH:0] shifted = {r[k][WIDTH-1:0],num_pipe[s][BIT_INDEX]};
                    wire ge = shifted >= {1'b0,div_pipe[s]};
                    assign r[k+1] = ge ? shifted-{1'b0,div_pipe[s]} : shifted;
                    assign q[k+1] = {q[k][N-2:0],ge};
                end
                else
                begin : Gen_Inactive
                    assign r[k+1] = r[k];
                    assign q[k+1] = q[k];
                end
            end
            always @(posedge clk or negedge rst)
            begin
                if (!rst)
                begin
                    num_pipe[s+1] <= 0;
                    quot_pipe[s+1] <= 0;
                    rem_pipe[s+1] <= 0;
                    div_pipe[s+1] <= 0;
                    neg_pipe[s+1] <= 0;
                    zero_pipe[s+1] <= 0;
                    valid_pipe[s+1] <= 0;
                end
                else
                begin
                    num_pipe[s+1] <= num_pipe[s];
                    quot_pipe[s+1] <= q[BITS_PER_STAGE];
                    rem_pipe[s+1] <= r[BITS_PER_STAGE];
                    div_pipe[s+1] <= div_pipe[s];
                    neg_pipe[s+1] <= neg_pipe[s];
                    zero_pipe[s+1] <= zero_pipe[s];
                    valid_pipe[s+1] <= valid_pipe[s];
                end
            end
        end
    endgenerate

    assign done = valid_pipe[STAGES];
    assign busy = |valid_pipe;
    assign quotient_mag = zero_pipe[STAGES] ? {N{1'b0}} : quot_pipe[STAGES];
    assign remainder_mag = zero_pipe[STAGES] ? {WIDTH{1'b0}} : rem_pipe[STAGES][WIDTH-1:0];
    assign div_by_zero = zero_pipe[STAGES];
    fixed_point_division #(
        .WIDTH(WIDTH),.FRAC_BITS(FRAC_BITS),
        .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN),.SATURATE(SATURATE)
    ) u_format (
        .quotient_mag(quotient_mag),.remainder_mag(remainder_mag),
        .divisor_mag(div_pipe[STAGES]),.quotient_negative(neg_pipe[STAGES]),
        .div_by_zero(div_by_zero),.result(result),
        .overflow(overflow),.inexact(inexact)
    );
endmodule
