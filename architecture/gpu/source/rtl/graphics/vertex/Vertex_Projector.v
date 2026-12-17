// Antigo vertex shader: Responsavel apenas pela projeção

module Vertex_Projector #(
    // Q16.16: near plane = 0.0625 por padrao.
    // Com FOCAL=400, este near plane tambem garante que 400/z caiba em Q16.16.
    parameter signed [31:0] NEAR_Z = 32'sh0000_1000,
    parameter integer ROUND_NEAREST_EVEN = 1,
    parameter integer FAST_PROJECTION = 1
)(
    input clk,
    input rst,
    input start,

    input signed [31:0] v1x,
    input signed [31:0] v1y,
    input signed [31:0] v1z,

    input signed [31:0] v2x,
    input signed [31:0] v2y,
    input signed [31:0] v2z,

    input signed [31:0] v3x,
    input signed [31:0] v3y,
    input signed [31:0] v3z,

    output reg signed [31:0] v1x_Out,
    output reg signed [31:0] v1y_Out,
    output reg signed [31:0] v1z_Out,

    output reg signed [31:0] v2x_Out,
    output reg signed [31:0] v2y_Out,
    output reg signed [31:0] v2z_Out,

    output reg signed [31:0] v3x_Out,
    output reg signed [31:0] v3y_Out,
    output reg signed [31:0] v3z_Out,

    output busy,
    output reg done,          // pulso de 1 ciclo; resultados/flags estaveis ate proximo start
    output reg valid,         // 1: coordenadas X/Y validas
    output reg invalid_z,     // z <= NEAR_Z; necessita clipping antes da projecao
    output reg div_by_zero,   // algum z == 0 (ou erro reportado pelo divisor)
    output reg overflow,      // divisao, multiplicacao ou soma do offset
    output reg inexact        // houve arredondamento/perda de precisao
);
    localparam signed [31:0] FOCAL_Q = 32'sh0190_0000; // 400,0 Q16.16
    // (FOCAL_Q << 16) >> 29 = 3200 < every accepted z when NEAR_Z>=4096.
    // For other near-plane configurations retain the generic divider.
    localparam integer PROJ_SKIP = (FAST_PROJECTION && NEAR_Z>=32'sh00001000) ? 19 : 0;
    localparam integer PROJ_BITS = PROJ_SKIP ? 2 : 3;
    localparam signed [32:0] OX_Q = 33'sd26214400;     // 400,0 Q16.16
    localparam signed [32:0] OY_Q = 33'sd19660800;     // 300,0 Q16.16

    localparam [2:0] ST_IDLE      = 3'd0,
                     ST_DIV_START = 3'd1,
                     ST_DIV_WAIT  = 3'd2,
                     ST_MUL_START = 3'd3,
                     ST_MUL_WAIT  = 3'd4,
                     ST_SCREEN    = 3'd5;

    reg [2:0] state;
    assign busy = (state != ST_IDLE);

    genvar i;
    integer j;

    // sinais de controle do divisor e multiplicador
    // Cada start e um pulso de 1 ciclo gerado pela FSM.
    wire start_Divisor       = (state == ST_DIV_START);
    wire start_Multiplicador = (state == ST_MUL_START);

    // Armazenar os vertices no momento do start evita mudancas durante o calculo.
    reg signed [31:0] x_reg [0:2];
    reg signed [31:0] y_reg [0:2];
    reg signed [31:0] z_reg [0:2];

    // V08.4: tres divisores totalmente dedicados, pipeline interno por estagios:
    // F_i = 400 / z_i. O mesmo F_i sera usado em X e Y.
    wire signed [31:0] div_result [0:2];
    reg  signed [31:0] div_saved  [0:2];
    wire [2:0] div_busy;
    wire [2:0] div_done;
    wire [2:0] div_zero;
    wire [2:0] div_ov;
    wire [2:0] div_inex;
    reg  [2:0] div_seen;
    reg  [2:0] div_zero_seen;
    reg  [2:0] div_ov_seen;
    reg  [2:0] div_inex_seen;

    // Gen_Divisor[0] = fator de perspectiva do v1: 400/v1z
    // Gen_Divisor[1] = fator de perspectiva do v2: 400/v2z
    // Gen_Divisor[2] = fator de perspectiva do v3: 400/v3z
    //gerando os divisores para x e y screen space:
    // Em vez de 6 divisoes (x/z e y/z), calculamos 3 fatores comuns 400/z.
    generate
        for (i = 0; i < 3; i = i + 1) begin : Gen_Divisor
            div_q_fixed_parallel #(
                .WIDTH(32),
                .FRAC_BITS(16),
                .BITS_PER_STAGE(PROJ_BITS),
                .SKIP_MSB_BITS(PROJ_SKIP),
                .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN),
                .SATURATE(1)
            ) divisor (
                .clk(clk),
                .rst(rst),
                .start(start_Divisor),
                .a(FOCAL_Q),
                .b(z_reg[i]),
                .busy(div_busy[i]),
                .done(div_done[i]),
                .result(div_result[i]),
                .div_by_zero(div_zero[i]),
                .overflow(div_ov[i]),
                .inexact(div_inex[i]),
                .quotient_mag(),
                .remainder_mag()
            );
        end
    endgenerate

    wire signed [31:0] mul_a [0:5];
    wire signed [31:0] mul_b [0:5];
    wire signed [31:0] mul_result [0:5];
    wire signed [32:0] screen_calc [0:5];
    wire [5:0] screen_ov;
    wire [5:0] mul_busy;
    wire [5:0] mul_done;
    wire [5:0] mul_ov;
    wire [5:0] mul_inex;
    reg  [5:0] mul_seen;
    reg  [5:0] mul_ov_seen;
    reg  [5:0] mul_inex_seen;
    reg signed [31:0] formatted_saved[0:5];

    //Gen_Multiplicador[0] = v1 em x
    //Gen_Multiplicador[1] = v2 em x
    //Gen_Multiplicador[2] = v3 em x
    //Gen_Multiplicador[3] = v1 em y
    //Gen_Multiplicador[4] = v2 em y
    //Gen_Multiplicador[5] = v3 em y

    //gerando os multiplicadores para x e y screen space:
    // x_screen = 400 + x*(400/z)
    // y_screen = 300 - y*(400/z)
    generate
        for (i = 0; i < 6; i = i + 1) begin : Gen_Multiplicador
            if (i < 3) begin : Gen_X
                assign mul_a[i] = x_reg[i];
                assign mul_b[i] = div_saved[i];
            end else begin : Gen_Y
                assign mul_a[i] = y_reg[i-3];
                assign mul_b[i] = -div_saved[i-3]; // inverte Y na tela
            end

            mul_q_fixed_parallel #(
                .WIDTH(32),
                .FRAC_BITS(16),
                .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN),
                .SATURATE(1)
            ) multiplicador (
                .clk(clk),
                .rst(rst),
                .start(start_Multiplicador),
                .a(mul_a[i]),
                .b(mul_b[i]),
                .busy(mul_busy[i]),
                .done(mul_done[i]),
                .result(mul_result[i]),
                .full_product(),
                .overflow(mul_ov[i]),
                .inexact(mul_inex[i])
            );

            // Soma do centro da tela com 33 bits para verificar overflow.
            assign screen_calc[i] = $signed({formatted_saved[i][31], formatted_saved[i]})
                                   + ((i < 3) ? OX_Q : OY_Q);
            assign screen_ov[i] = (screen_calc[i][32] != screen_calc[i][31]);
        end
    endgenerate

    // Cada divisor possui pipeline estatico independente; preservar captura de done por seguranca.
    // O Booth tem latencia fixa, mas usamos o mesmo protocolo nos multiplicadores.
    // Guardar as flags por instancia tambem: so OR de flags atuais pode perder
    // um erro de uma instancia que terminou varios ciclos antes.
    // inexact e informativa; invalid_z/div_by_zero/overflow invalidam o triangulo.
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            state <= ST_IDLE;
            div_seen <= 3'b0;
            div_zero_seen <= 3'b0;
            div_ov_seen <= 3'b0;
            div_inex_seen <= 3'b0;
            mul_seen <= 6'b0;
            mul_ov_seen <= 6'b0;
            mul_inex_seen <= 6'b0;
            for(j=0;j<6;j=j+1) formatted_saved[j]<=0;
            done <= 1'b0;
            valid <= 1'b0;
            invalid_z <= 1'b0;
            div_by_zero <= 1'b0;
            overflow <= 1'b0;
            inexact <= 1'b0;
            v1x_Out <= 0; v1y_Out <= 0; v1z_Out <= 0;
            v2x_Out <= 0; v2y_Out <= 0; v2z_Out <= 0;
            v3x_Out <= 0; v3y_Out <= 0; v3z_Out <= 0;
            for (j = 0; j < 3; j = j + 1) begin
                x_reg[j] <= 0;
                y_reg[j] <= 0;
                z_reg[j] <= 0;
                div_saved[j] <= 0;
            end
        end else begin
            done <= 1'b0;
            case (state)
                ST_IDLE: begin
                    if (start) begin
                        valid <= 1'b0;
                        invalid_z <= 1'b0;
                        div_by_zero <= 1'b0;
                        overflow <= 1'b0;
                        inexact <= 1'b0;
                        div_seen <= 3'b0;
                        div_zero_seen <= 3'b0;
                        div_ov_seen <= 3'b0;
                        div_inex_seen <= 3'b0;
                        mul_seen <= 6'b0;
                        mul_ov_seen <= 6'b0;
                        mul_inex_seen <= 6'b0;

                        x_reg[0] <= v1x; y_reg[0] <= v1y; z_reg[0] <= v1z;
                        x_reg[1] <= v2x; y_reg[1] <= v2y; z_reg[1] <= v2z;
                        x_reg[2] <= v3x; y_reg[2] <= v3y; z_reg[2] <= v3z;
                        // Z preservado em Q16.16 (profundidade de entrada).
                        v1z_Out <= v1z; v2z_Out <= v2z; v3z_Out <= v3z;

                        // Sem clipping: abortar se qualquer vertice estiver no/atras do near plane.
                        if ((v1z <= NEAR_Z) || (v2z <= NEAR_Z) || (v3z <= NEAR_Z)) begin
                            invalid_z <= 1'b1;
                            div_by_zero <= (v1z == 0) || (v2z == 0) || (v3z == 0);
                            v1x_Out <= 0; v1y_Out <= 0;
                            v2x_Out <= 0; v2y_Out <= 0;
                            v3x_Out <= 0; v3y_Out <= 0;
                            done <= 1'b1;
                        end else begin
                            state <= ST_DIV_START;
                        end
                    end
                end

                ST_DIV_START: begin
                    // start_Divisor=1 neste ciclo; 3 divisores aceitam na proxima borda.
                    state <= ST_DIV_WAIT;
                end

                ST_DIV_WAIT: begin
                    for (j = 0; j < 3; j = j + 1) begin
                        if (div_done[j]) begin
                            div_saved[j] <= div_result[j];
                            div_seen[j] <= 1'b1;
                            div_zero_seen[j] <= div_zero[j];
                            div_ov_seen[j] <= div_ov[j];
                            div_inex_seen[j] <= div_inex[j];
                        end
                    end
                    if (&(div_seen | div_done)) begin
                        inexact <= |(div_inex_seen | (div_inex & div_done));
                        if ((|(div_zero_seen | (div_zero & div_done))) ||
                            (|(div_ov_seen | (div_ov & div_done)))) begin
                            div_by_zero <= |(div_zero_seen | (div_zero & div_done));
                            overflow <= |(div_ov_seen | (div_ov & div_done));
                            v1x_Out <= 0; v1y_Out <= 0;
                            v2x_Out <= 0; v2y_Out <= 0;
                            v3x_Out <= 0; v3y_Out <= 0;
                            done <= 1'b1;
                            state <= ST_IDLE;
                        end else begin
                            state <= ST_MUL_START;
                        end
                    end
                end

                ST_MUL_START: begin
                    // div_saved[] ja contem 3 fatores (400/z), compartilhados em X e Y.
                    state <= ST_MUL_WAIT;
                end

                ST_MUL_WAIT: begin
                    for (j = 0; j < 6; j = j + 1) begin
                        if (mul_done[j]) begin
                            mul_seen[j] <= 1'b1;
                            formatted_saved[j] <= mul_result[j];
                            mul_ov_seen[j] <= mul_ov[j];
                            mul_inex_seen[j] <= mul_inex[j];
                        end
                    end

                    if (&(mul_seen | mul_done)) state <= ST_SCREEN;
                end
                ST_SCREEN: begin
                        inexact <= inexact | (|mul_inex_seen);
                        overflow <= (|mul_ov_seen) | (|screen_ov);
                        if ((|mul_ov_seen) || (|screen_ov)) begin
                            v1x_Out <= 0; v1y_Out <= 0;
                            v2x_Out <= 0; v2y_Out <= 0;
                            v3x_Out <= 0; v3y_Out <= 0;
                            valid <= 1'b0;
                        end else begin
                            v1x_Out <= screen_calc[0][31:0];
                            v2x_Out <= screen_calc[1][31:0];
                            v3x_Out <= screen_calc[2][31:0];
                            v1y_Out <= screen_calc[3][31:0];
                            v2y_Out <= screen_calc[4][31:0];
                            v3y_Out <= screen_calc[5][31:0];
                            valid <= 1'b1;
                        end
                        done <= 1'b1;
                        state <= ST_IDLE;
                end

                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule
