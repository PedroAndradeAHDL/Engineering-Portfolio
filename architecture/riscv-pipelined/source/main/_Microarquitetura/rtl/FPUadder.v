module FPUadder
(
    input  [31:0] a,
    input  [31:0] b,
    input         op, // 0 = add, 1 = sub (a - b)
    output reg [31:0] results,
    output reg [1:0]  compare
);

    reg        sign_a, sign_b;
    reg [7:0]  exp_a, exp_b, exp_r;
    reg [23:0] mant_a, mant_b;
    reg [24:0] mant_r;
    reg        sign_r;

    integer shift;
    integer i;

    always @(*)
    begin
        // ========================
        // Decompose
        // ========================
        sign_a = a[31];
        sign_b = b[31] ^ op; // aplica subtracao aqui

        exp_a = a[30:23];
        exp_b = b[30:23];

        mant_a = (exp_a == 0) ? 24'd0 : {1'b1, a[22:0]};
        mant_b = (exp_b == 0) ? 24'd0 : {1'b1, b[22:0]};

        // ========================
        // Compare (para min/max)
        // ========================
        if (exp_a > exp_b)
        begin
            compare = 0;
        end
        else if (exp_b > exp_a)
        begin
            compare = 1;
        end
        else
        begin
            if (mant_a > mant_b)
                compare = 0;
            else if (mant_a < mant_b)
                compare = 1;
            else
                compare = 2;
        end

        // ========================
        // Align
        // ========================
        if (exp_a > exp_b)
        begin
            shift   = exp_a - exp_b;
            mant_b  = mant_b >> shift;
            exp_r   = exp_a;
        end
        else if (exp_b > exp_a)
        begin
            shift   = exp_b - exp_a;
            mant_a  = mant_a >> shift;
            exp_r   = exp_b;
        end
        else
        begin
            exp_r = exp_a;
        end

        // ========================
        // Add/Sub mantissas
        // ========================
        if (sign_a == sign_b)
        begin
            mant_r = mant_a + mant_b;
            sign_r = sign_a;
        end
        else
        begin
            if (mant_a >= mant_b)
            begin
                mant_r = mant_a - mant_b;
                sign_r = sign_a;
            end
            else
            begin
                mant_r = mant_b - mant_a;
                sign_r = sign_b;
            end
        end

        // ========================
        // Normalize
        // ========================
        if (mant_r == 0)
        begin
            results = 32'd0;
        end
        else
        begin
            // overflow
            if (mant_r[24])
            begin
                mant_r = mant_r >> 1;
                exp_r  = exp_r + 1;
            end
            else
            begin
                // normalizacao com limite fixo (SEM while)
                for (i = 0; i < 24; i = i + 1)
                begin
                    if (mant_r[23] == 0 && exp_r > 0)
                    begin
                        mant_r = mant_r << 1;
                        exp_r  = exp_r - 1;
                    end
                end
            end

            // ========================
            // Compose
            // ========================
            results[31]    = sign_r;
            results[30:23] = exp_r;
            results[22:0]  = mant_r[22:0];
        end
    end

endmodule