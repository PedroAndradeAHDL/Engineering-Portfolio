`timescale 1ns/1ps

// Triangle Setup da GPU: entrada em coordenadas de tela Q16.16.
// Gera 3 edge functions F(x,y) = A*x + B*y + C:
//   A: Q16.16 com 33 bits (diferenca de duas coordenadas signed 32)
//   B: Q16.16 com 33 bits
//   C: Q32.32 com 65 bits (subtracao de dois produtos signed 64)
// O setup tambem avalia as tres funcoes F no starting corner em Q32.32,
// com 67 bits, com multiplicadores fisicos independentes.
// Para varredura incremental de 1 pixel: F(x+1,y)=F(x,y)+step_x,
// F(x,y+1)=F(x,y)+step_y, sendo step_x=A<<16, step_y=B<<16.
// O raster deve aceitar F < 0, ou F == 0 apenas em aresta Top-Left.
//
// As arestas sao AB, BC e CA (vertices v1, v2, v3).
// Se a entrada vier no sentido oposto, os coeficientes de todas as arestas
// serao invertidos para garantir INTERIOR NEGATIVO e Top-Left coerente.
//
// Bounding box em Q16.16, limitada a [0, WIDTH-1] x [0, HEIGHT-1].
// Amostragem do raster assumida nos pontos inteiros (x,y), nao em (x+.5,y+.5).
// O menor indice de pixel e ceil(minimo geometrico) e o maior e floor(maximo).
// starting corner e (bbox_min_x, bbox_min_y).
//
// Reset assincrono ativo baixo. start so e aceito quando busy=0.
// done: pulso de 1 ciclo; valid: resultado utilizavel, mantido ate novo start.
module Triangle_Setup
    #(
        parameter integer SCREEN_WIDTH = 800,
        parameter integer SCREEN_HEIGHT = 600
    )(
        input clk,
        input rst,
        input start,
        input light_override_valid,
        input [16:0] light_override_intensity,

        input signed [31:0] v1x,
        input signed [31:0] v1y,
        input signed [31:0] v2x,
        input signed [31:0] v2y,
        input signed [31:0] v3x,
        input signed [31:0] v3y,

        // Normal 3D JA ROTACIONADA pelo Vertex Shader (signed Q16.16).
        input signed [31:0] normal_x,
        input signed [31:0] normal_y,
        input signed [31:0] normal_z,

        // Direcao da face para a luz, no mesmo referencial (signed Q16.16).
        input signed [31:0] light_x,
        input signed [31:0] light_y,
        input signed [31:0] light_z,

        output reg signed [32:0] A_AB,
        output reg signed [32:0] B_AB,
        output reg signed [64:0] C_AB,
        output reg signed [32:0] A_BC,
        output reg signed [32:0] B_BC,
        output reg signed [64:0] C_BC,
        output reg signed [32:0] A_CA,
        output reg signed [32:0] B_CA,
        output reg signed [64:0] C_CA,

        // Valores iniciais das Edge Functions no starting corner (Q32.32).
        output reg signed [66:0] F_start_AB,
        output reg signed [66:0] F_start_BC,
        output reg signed [66:0] F_start_CA,

        // Incrementos por UM pixel, ja convertidos para Q32.32.
        output reg signed [66:0] step_x_AB,
        output reg signed [66:0] step_y_AB,
        output reg signed [66:0] step_x_BC,
        output reg signed [66:0] step_y_BC,
        output reg signed [66:0] step_x_CA,
        output reg signed [66:0] step_y_CA,

        output reg signed [31:0] bbox_min_x,
        output reg signed [31:0] bbox_max_x,
        output reg signed [31:0] bbox_min_y,
        output reg signed [31:0] bbox_max_y,
        output reg signed [31:0] start_corner_x,
        output reg signed [31:0] start_corner_y,

        output reg is_top_left_AB,
        output reg is_top_left_BC,
        output reg is_top_left_CA,

        // Intensidade flat-shading unsigned Q0.16: 0..65536.
        output reg [16:0] light_intensity,

        output busy,
        output reg done,
        output reg valid
    );

        localparam [3:0] ST_IDLE=4'd0,
                         ST_C_START=4'd1,
                         ST_C_WAIT=4'd2,
                         ST_F_START=4'd3,
                         ST_F_WAIT=4'd4,
                         ST_FINALIZE=4'd5,
                         ST_AREA_PAIR=4'd6,
                         ST_AREA=4'd7,
                         ST_NORMALIZE=4'd8,
                         ST_F_ACCUM=4'd9;
        reg [3:0] state;
        reg light_override_valid_reg;
        reg [16:0] light_override_intensity_reg;
        reg signed [31:0] x_reg [0:2],y_reg [0:2];
        reg signed [64:0] c_reg [0:2];
        reg signed [66:0] f_reg [0:2];
        assign busy=(state!=ST_IDLE);

        // Iluminacao calcula em paralelo com as Edge Functions.
        // O sinal valid fica retido ate o proximo start.
        wire light_done;
        wire light_valid;
        wire light_busy;
        wire [16:0] calculated_intensity;
        wire light_start;

        assign light_start = (state == ST_IDLE) && start;

        Face_Lighting u_face_lighting
        (
            .clk(clk),
            .rst(rst),
            .start(light_start),
            .normal_x(normal_x),
            .normal_y(normal_y),
            .normal_z(normal_z),
            .light_x(light_x),
            .light_y(light_y),
            .light_z(light_z),
            .intensity(calculated_intensity),
            .busy(light_busy),
            .done(light_done),
            .valid(light_valid)
        );

        // Declaracoes antecipadas: estes sinais sao utilizados pelos
        // multiplicadores antes do trecho que calcula seus valores.
        // Evita redes implicitas e redeclaracoes no ModelSim (vlog-2730/2388).
        reg signed [66:0] area_pair, signed_area;
        reg signed [32:0] a_delta [0:2], b_delta [0:2];
        reg signed [66:0] f_pair [0:2];
        wire flip_winding;
        reg signed [32:0] a_normal [0:2];
        reg signed [32:0] b_normal [0:2];
        reg signed [64:0] c_normal [0:2];
        wire top_left [0:2];
        wire signed [31:0] x0_clipped;
        wire signed [31:0] x1_clipped;
        wire signed [31:0] y0_clipped;
        wire signed [31:0] y1_clipped;
        wire has_pixels;

        // DOZE multiplicadores independentes 34x34:
        // seis para os C das tres arestas; seis para F inicial das tres.
        // As duas fases dependem entre si, mas NAO compartilham ALUs.
        wire [5:0] c_done,f_done;
        wire signed [67:0] c_products [0:5];
        wire signed [67:0] f_products [0:5];
        wire signed [64:0] c_calc [0:2];
        wire signed [66:0] f_calc [0:2];
        wire signed [66:0] f_pair_calc [0:2];
        reg signed [31:0] initial_x_q;
        reg signed [31:0] initial_y_q;
        wire c_start = (state == ST_C_START);
        wire f_start = (state == ST_F_START) && (signed_area != 67'sd0) && has_pixels;
        genvar e;
        generate
            for(e=0;e<3;e=e+1)
            begin : Gen_Edge_Mul
                localparam integer NEXT = (e==2) ? 0 : e+1;
                mul_full_parallel #(.WIDTH(34),.PIPE_SPLIT(1)) u_c_xy (
                    .clk(clk),.rst(rst),.start(c_start),
                    .a({{2{x_reg[e][31]}},x_reg[e]}),
                    .b({{2{y_reg[NEXT][31]}},y_reg[NEXT]}),
                    .full_product(c_products[2*e]),.done(c_done[2*e]),.busy()
                );
                mul_full_parallel #(.WIDTH(34),.PIPE_SPLIT(1)) u_c_yx (
                    .clk(clk),.rst(rst),.start(c_start),
                    .a({{2{x_reg[NEXT][31]}},x_reg[NEXT]}),
                    .b({{2{y_reg[e][31]}},y_reg[e]}),
                    .full_product(c_products[2*e+1]),.done(c_done[2*e+1]),.busy()
                );
                assign c_calc[e] = $signed(c_products[2*e][64:0]) -
                                   $signed(c_products[2*e+1][64:0]);
                mul_full_parallel #(.WIDTH(34),.PIPE_SPLIT(1)) u_f_ax (
                    .clk(clk),.rst(rst),.start(f_start),
                    .a({a_normal[e][32],a_normal[e]}),
                    .b({{2{initial_x_q[31]}},initial_x_q}),
                    .full_product(f_products[2*e]),.done(f_done[2*e]),.busy()
                );
                mul_full_parallel #(.WIDTH(34),.PIPE_SPLIT(1)) u_f_by (
                    .clk(clk),.rst(rst),.start(f_start),
                    .a({b_normal[e][32],b_normal[e]}),
                    .b({{2{initial_y_q[31]}},initial_y_q}),
                    .full_product(f_products[2*e+1]),.done(f_done[2*e+1]),.busy()
                );
                assign f_pair_calc[e] = $signed(f_products[2*e][66:0]) +
                                        $signed(f_products[2*e+1][66:0]);
                assign f_calc[e] = f_pair[e] + $signed({{2{c_normal[e][64]}},c_normal[e]});
            end
        endgenerate

        // Diferencas com 33 bits: a subtracao signed nao pode perder o carry.
        wire signed [32:0] a_raw [0:2];
        wire signed [32:0] b_raw [0:2];

        assign a_raw[0] = $signed({y_reg[0][31], y_reg[0]}) - $signed({y_reg[1][31], y_reg[1]});
        assign b_raw[0] = $signed({x_reg[1][31], x_reg[1]}) - $signed({x_reg[0][31], x_reg[0]});
        assign a_raw[1] = $signed({y_reg[1][31], y_reg[1]}) - $signed({y_reg[2][31], y_reg[2]});
        assign b_raw[1] = $signed({x_reg[2][31], x_reg[2]}) - $signed({x_reg[1][31], x_reg[1]});
        assign a_raw[2] = $signed({y_reg[2][31], y_reg[2]}) - $signed({y_reg[0][31], y_reg[0]});
        assign b_raw[2] = $signed({x_reg[0][31], x_reg[0]}) - $signed({x_reg[2][31], x_reg[2]});

        // A soma dos tres coeficientes C equivale a duas vezes a area
        // orientada geometrica, escalada por 2^32 (area do paralelogramo).
        // V570: area em dois estagios registrados; modulo 2^67 preservado.
        assign flip_winding = (signed_area > 67'sd0);


        genvar g;
        generate
            for (g = 0; g < 3; g = g + 1)
            begin : Gen_Normalizacao

                    // dy > 0 ou (dy == 0 e dx < 0).
                    // Como A = -dy e B = dx:
                    assign top_left[g] = (a_normal[g] < 33'sd0) ||
                                         ((a_normal[g] == 33'sd0) && (b_normal[g] < 33'sd0));
                end
        endgenerate

        // Extremos do triangulo em Q16.16 signed.
        wire signed [31:0] x_min_q;
        wire signed [31:0] x_max_q;
        wire signed [31:0] y_min_q;
        wire signed [31:0] y_max_q;

        assign x_min_q = (x_reg[0] <= x_reg[1]) ?
                         ((x_reg[0] <= x_reg[2]) ? x_reg[0] : x_reg[2]) :
                         ((x_reg[1] <= x_reg[2]) ? x_reg[1] : x_reg[2]);
        assign x_max_q = (x_reg[0] >= x_reg[1]) ?
                         ((x_reg[0] >= x_reg[2]) ? x_reg[0] : x_reg[2]) :
                         ((x_reg[1] >= x_reg[2]) ? x_reg[1] : x_reg[2]);
        assign y_min_q = (y_reg[0] <= y_reg[1]) ?
                         ((y_reg[0] <= y_reg[2]) ? y_reg[0] : y_reg[2]) :
                         ((y_reg[1] <= y_reg[2]) ? y_reg[1] : y_reg[2]);
        assign y_max_q = (y_reg[0] >= y_reg[1]) ?
                         ((y_reg[0] >= y_reg[2]) ? y_reg[0] : y_reg[2]) :
                         ((y_reg[1] >= y_reg[2]) ? y_reg[1] : y_reg[2]);

        // Raster em posicoes inteiras: ceil(min) e floor(max).
        // >>>16 fornece floor inclusive para valores negativos.
        wire signed [31:0] x_min_px;
        wire signed [31:0] x_max_px;
        wire signed [31:0] y_min_px;
        wire signed [31:0] y_max_px;

        assign x_min_px = (x_min_q >>> 16) + ((|x_min_q[15:0]) ? 32'sd1 : 32'sd0);
        assign x_max_px = x_max_q >>> 16;
        assign y_min_px = (y_min_q >>> 16) + ((|y_min_q[15:0]) ? 32'sd1 : 32'sd0);
        assign y_max_px = y_max_q >>> 16;

        // Intersecao do bbox com a tela [0..799] x [0..599].

        assign x0_clipped = (x_min_px < 0) ? 32'sd0 : x_min_px;
        assign x1_clipped = (x_max_px >= SCREEN_WIDTH) ? (SCREEN_WIDTH - 1) : x_max_px;
        assign y0_clipped = (y_min_px < 0) ? 32'sd0 : y_min_px;
        assign y1_clipped = (y_max_px >= SCREEN_HEIGHT) ? (SCREEN_HEIGHT - 1) : y_max_px;

        assign has_pixels = (x0_clipped <= x1_clipped) &&
                            (y0_clipped <= y1_clipped) &&
                            (x1_clipped >= 0) && (y1_clipped >= 0) &&
                            (x0_clipped < SCREEN_WIDTH) && (y0_clipped < SCREEN_HEIGHT);

        // Para mover o raster um pixel inteiro, A e B (Q16.16) devem
        // ser multiplicados por 2^16 antes de somar a F (Q32.32).
        wire signed [66:0] delta_x [0:2];
        wire signed [66:0] delta_y [0:2];

        generate
            for (g = 0; g < 3; g = g + 1)
            begin : Gen_Incrementos
                    assign delta_x[g] = $signed({{34{a_normal[g][32]}}, a_normal[g]}) <<< 16;
                    assign delta_y[g] = $signed({{34{b_normal[g][32]}}, b_normal[g]}) <<< 16;
                end
        endgenerate

        integer i;
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
            begin
                area_pair <= 0; signed_area <= 0;
                initial_x_q <= 0; initial_y_q <= 0;
                for(i=0;i<3;i=i+1)
                begin
                    a_delta[i]<=0; b_delta[i]<=0;
                    a_normal[i]<=0; b_normal[i]<=0; c_normal[i]<=0;
                    f_pair[i]<=0;
                end
                state <= ST_IDLE;
                x_reg[0] <= 0; x_reg[1] <= 0; x_reg[2] <= 0;
                y_reg[0] <= 0; y_reg[1] <= 0; y_reg[2] <= 0;
                c_reg[0] <= 0; c_reg[1] <= 0; c_reg[2] <= 0;
                f_reg[0] <= 0; f_reg[1] <= 0; f_reg[2] <= 0;

                A_AB <= 0; B_AB <= 0; C_AB <= 0;
                A_BC <= 0; B_BC <= 0; C_BC <= 0;
                A_CA <= 0; B_CA <= 0; C_CA <= 0;
                F_start_AB <= 0; F_start_BC <= 0; F_start_CA <= 0;
                step_x_AB <= 0; step_y_AB <= 0;
                step_x_BC <= 0; step_y_BC <= 0;
                step_x_CA <= 0; step_y_CA <= 0;
                bbox_min_x <= 0; bbox_max_x <= 0;
                bbox_min_y <= 0; bbox_max_y <= 0;
                start_corner_x <= 0; start_corner_y <= 0;
                is_top_left_AB <= 1'b0;
                is_top_left_BC <= 1'b0;
                is_top_left_CA <= 1'b0;
                light_intensity <= 17'd0;
                light_override_valid_reg <= 1'b0;
                light_override_intensity_reg <= 17'd0;
                valid <= 1'b0;
                done <= 1'b0;
            end
            else
            begin
                done <= 1'b0;
                case (state)
                    ST_IDLE:
                    begin
                        if(start)
                        begin
                            if (light_override_valid)
                                light_override_valid_reg <= 1'b1;
                            else
                                light_override_valid_reg <= 1'b0;
                            light_override_intensity_reg <= light_override_intensity;
                            x_reg[0]<=v1x; y_reg[0]<=v1y;
                            x_reg[1]<=v2x; y_reg[1]<=v2y;
                            x_reg[2]<=v3x; y_reg[2]<=v3y;
                            c_reg[0]<=0; c_reg[1]<=0; c_reg[2]<=0;
                            f_reg[0]<=0; f_reg[1]<=0; f_reg[2]<=0;
                            light_intensity<=0;
                            valid<=0;
                            state<=ST_C_START;
                        end
                    end
                    ST_C_START: state<=ST_C_WAIT;
                    ST_C_WAIT:
                    begin
                        if (&c_done)
                        begin
                            c_reg[0]<=c_calc[0];
                            c_reg[1]<=c_calc[1];
                            c_reg[2]<=c_calc[2];
                            state<=ST_AREA_PAIR;
                        end
                    end
                    ST_AREA_PAIR:
                    begin
                        area_pair <= $signed({{2{c_reg[0][64]}},c_reg[0]}) +
                                     $signed({{2{c_reg[1][64]}},c_reg[1]});
                        initial_x_q <= x0_clipped <<< 16;
                        initial_y_q <= y0_clipped <<< 16;
                        for(i=0;i<3;i=i+1)
                        begin
                            a_delta[i]<=a_raw[i]; b_delta[i]<=b_raw[i];
                        end
                        state<=ST_AREA;
                    end
                    ST_AREA:
                    begin
                        signed_area <= area_pair + $signed({{2{c_reg[2][64]}},c_reg[2]});
                        state<=ST_NORMALIZE;
                    end
                    ST_NORMALIZE:
                    begin
                        for(i=0;i<3;i=i+1)
                        begin
                            a_normal[i]<=flip_winding ? -a_delta[i] : a_delta[i];
                            b_normal[i]<=flip_winding ? -b_delta[i] : b_delta[i];
                            c_normal[i]<=flip_winding ? -c_reg[i] : c_reg[i];
                        end
                        state<=ST_F_START;
                    end
                    ST_F_START:
                    begin
                        if ((signed_area == 67'sd0) || !has_pixels)
                            state<=ST_FINALIZE;
                        else
                            state<=ST_F_WAIT;
                    end
                    ST_F_WAIT:
                    begin
                        if (&f_done)
                        begin
                            f_pair[0]<=f_pair_calc[0];
                            f_pair[1]<=f_pair_calc[1];
                            f_pair[2]<=f_pair_calc[2];
                            state<=ST_F_ACCUM;
                        end
                    end
                    ST_F_ACCUM:
                    begin
                        f_reg[0]<=f_calc[0];
                        f_reg[1]<=f_calc[1];
                        f_reg[2]<=f_calc[2];
                        state<=ST_FINALIZE;
                    end
                    ST_FINALIZE:
                    begin
                        // Espera a iluminacao apenas se ainda estiver em progresso.
                        // Isso garante a associacao da intensidade com o triangulo.
                        if (light_valid)
                        begin
                            if ((signed_area != 67'sd0) && has_pixels)
                            begin
                                A_AB <= a_normal[0]; B_AB <= b_normal[0]; C_AB <= c_normal[0];
                                A_BC <= a_normal[1]; B_BC <= b_normal[1]; C_BC <= c_normal[1];
                                A_CA <= a_normal[2]; B_CA <= b_normal[2]; C_CA <= c_normal[2];
                                F_start_AB <= f_reg[0];
                                F_start_BC <= f_reg[1];
                                F_start_CA <= f_reg[2];
                                step_x_AB <= delta_x[0]; step_y_AB <= delta_y[0];
                                step_x_BC <= delta_x[1]; step_y_BC <= delta_y[1];
                                step_x_CA <= delta_x[2]; step_y_CA <= delta_y[2];
                                bbox_min_x <= x0_clipped <<< 16;
                                bbox_max_x <= x1_clipped <<< 16;
                                bbox_min_y <= y0_clipped <<< 16;
                                bbox_max_y <= y1_clipped <<< 16;
                                start_corner_x <= x0_clipped <<< 16;
                                start_corner_y <= y0_clipped <<< 16;
                                is_top_left_AB <= top_left[0];
                                is_top_left_BC <= top_left[1];
                                is_top_left_CA <= top_left[2];
                                light_intensity <= light_override_valid_reg ? light_override_intensity_reg : calculated_intensity;
                                valid <= 1'b1;
                            end
                            else
                            begin
                                A_AB <= 0; B_AB <= 0; C_AB <= 0;
                                A_BC <= 0; B_BC <= 0; C_BC <= 0;
                                A_CA <= 0; B_CA <= 0; C_CA <= 0;
                                F_start_AB <= 0; F_start_BC <= 0; F_start_CA <= 0;
                                step_x_AB <= 0; step_y_AB <= 0;
                                step_x_BC <= 0; step_y_BC <= 0;
                                step_x_CA <= 0; step_y_CA <= 0;
                                bbox_min_x <= 0; bbox_max_x <= 0;
                                bbox_min_y <= 0; bbox_max_y <= 0;
                                start_corner_x <= 0; start_corner_y <= 0;
                                is_top_left_AB <= 1'b0;
                                is_top_left_BC <= 1'b0;
                                is_top_left_CA <= 1'b0;
                                light_intensity <= 17'd0;
                                valid <= 1'b0;
                            end
                            done <= 1'b1;
                            state <= ST_IDLE;
                        end
                    end

                    default:
                    begin
                        state <= ST_IDLE;
                    end
                endcase
            end
        end
endmodule
