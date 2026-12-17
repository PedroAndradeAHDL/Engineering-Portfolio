// intensity: unsigned Q0.16 com 17 bits (0..65536; 1.0 = 17'h10000).
// Produto escalar: Nx*Lx + Ny*Ly + Nz*Lz, clamp entre zero e um.
// Tres multiplicadores 32x32 em paralelo, sem compartilhamento.

module Face_Lighting
#(
    parameter [16:0] MIN_INTENSITY_Q016 = 17'd9830 // 15% de 65536, Q0.16
)
(
    input clk,
    input rst,
    input start,

    input signed [31:0] normal_x,
    input signed [31:0] normal_y,
    input signed [31:0] normal_z,
    input signed [31:0] light_x,
    input signed [31:0] light_y,
    input signed [31:0] light_z,

    output reg [16:0] intensity,
    output busy,
    output reg done,
    output reg valid
);

    localparam [1:0] ST_IDLE = 2'd0,
                     ST_MUL_START = 2'd1,
                     ST_MUL_WAIT = 2'd2,
                     ST_FINALIZE = 2'd3;
    reg [1:0] state;
    reg signed [31:0] normal_reg [0:2];
    reg signed [31:0] light_reg [0:2];
    reg signed [65:0] sum_q32_32;
    wire mul_start = (state == ST_MUL_START);
    wire [2:0] mul_done;
    wire signed [63:0] products [0:2];
    wire signed [65:0] dot_sum =
        $signed({{2{products[0][63]}},products[0]}) +
        $signed({{2{products[1][63]}},products[1]}) +
        $signed({{2{products[2][63]}},products[2]});
    assign busy = (state != ST_IDLE);
    genvar k;
    generate
        for(k=0;k<3;k=k+1)
        begin : Gen_Lighting_Mul
            mul_full_parallel #(.WIDTH(32)) u_mul (
                .clk(clk),.rst(rst),.start(mul_start),
                .a(normal_reg[k]),.b(light_reg[k]),
                .full_product(products[k]),.done(mul_done[k]),.busy()
            );
        end
    endgenerate

    // O Q32.32 acumulado e convertido a Q0.16 somente uma vez,
    // depois da soma dos tres produtos, evitando erro por termo.
    wire signed [65:0] ONE_Q32_32;
    assign ONE_Q32_32 = 66'sd4294967296;

    integer i;
    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            state <= ST_IDLE;
            sum_q32_32 <= 66'sd0;
            intensity <= 17'd0;
            done <= 1'b0;
            valid <= 1'b0;
            for (i = 0; i < 3; i = i + 1)
            begin
                normal_reg[i] <= 32'sd0;
                light_reg[i] <= 32'sd0;
            end
        end
        else
        begin
            done <= 1'b0;
            case (state)
                ST_IDLE:
                begin
                    if (start)
                    begin
                        normal_reg[0] <= normal_x;
                        normal_reg[1] <= normal_y;
                        normal_reg[2] <= normal_z;
                        light_reg[0] <= light_x;
                        light_reg[1] <= light_y;
                        light_reg[2] <= light_z;
                        sum_q32_32 <= 66'sd0;
                        intensity <= 17'd0;
                        valid <= 1'b0;
                        state <= ST_MUL_START;
                    end
                end

                ST_MUL_START:
                begin
                    // u_mul captura os operandos nesta borda.
                    state <= ST_MUL_WAIT;
                end

                ST_MUL_WAIT:
                begin
                    if (&mul_done)
                    begin
                        sum_q32_32 <= dot_sum;
                        state <= ST_FINALIZE;
                    end
                end

                ST_FINALIZE:
                begin
                    // V08.2: piso de iluminacao ambiente (nao aditivo).
                    // O Q32.32 e convertido somente uma vez a Q0.16.
                    // Saturacao em 1.0 mantida; 0/valores negativos
                    // nao produzem mais faces totalmente pretas.
                    if (sum_q32_32 <= 66'sd0)
                    begin
                        intensity <= MIN_INTENSITY_Q016;
                    end
                    else if (sum_q32_32 >= ONE_Q32_32)
                    begin
                        intensity <= 17'h10000;
                    end
                    else if ({1'b0, sum_q32_32[32:16]} < MIN_INTENSITY_Q016)
                    begin
                        intensity <= MIN_INTENSITY_Q016;
                    end
                    else
                    begin
                        intensity <= sum_q32_32[32:16];
                    end
                    valid <= 1'b1;
                    done <= 1'b1;
                    state <= ST_IDLE;
                end

                default:
                begin
                    state <= ST_IDLE;
                end
            endcase
        end
    end
endmodule
