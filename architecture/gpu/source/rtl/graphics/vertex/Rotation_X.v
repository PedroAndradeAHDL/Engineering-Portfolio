`timescale 1ns/1ps

// Rotacao X de um triangulo + UMA normal da face, em Q16.16 signed.
// A fase 'theta' indexa SinCos_LUT (1024 passos/volta).
// Uma LUT e 16 multiplicadores Q16.16 dedicados, sem compartilhamento:
//   por vetor: y'=y*cos-z*sin, z'=y*sin+z*cos
//   quatro vetores: 3 vertices + 1 normal.
// Quando theta=0, percorre a FSM e devolve bit a bit os valores originais;
// nao executa multiplicacoes que poderiam introduzir erro de arredondamento.
// Reset EXTERNO: assincrono ativo baixo (rst=0). A multiplicacao paralela
// tambem usa reset assincrono ativo baixo: ligar rst diretamente.
module Rotation_X #(
    parameter integer ROUND_NEAREST_EVEN = 1
)(
    input clk,
    input rst,
    input start,
    input [9:0] theta,

    input signed [31:0] v1x, v1y, v1z,
    input signed [31:0] v2x, v2y, v2z,
    input signed [31:0] v3x, v3y, v3z,
    input signed [31:0] normal_x, normal_y, normal_z,

    output reg signed [31:0] v1x_Rot, v1y_Rot, v1z_Rot,
    output reg signed [31:0] v2x_Rot, v2y_Rot, v2z_Rot,
    output reg signed [31:0] v3x_Rot, v3y_Rot, v3z_Rot,
    output reg signed [31:0] normal_x_Rot, normal_y_Rot, normal_z_Rot,
    output busy,
    output reg done,
    output reg overflow,
    output reg inexact,
    output reg zero_angle
);
    localparam [2:0] ST_IDLE=3'd0,
                     ST_LUT_START=3'd1,
                     ST_LUT_WAIT=3'd2,
                     ST_PREP=3'd3,
                     ST_MUL_START=3'd4,
                     ST_MUL_WAIT=3'd5;
    reg [2:0] state;
    assign busy = (state != ST_IDLE);
    reg [9:0] theta_reg;
    reg signed [31:0] x_reg [0:3], y_reg [0:3],z_reg [0:3];
    reg signed [31:0] sine_reg,cosine_reg;
    wire lut_en = (state == ST_LUT_START);
    wire signed [31:0] lut_sin,lut_cos;
    wire lut_valid;
    SinCos_LUT u_sincos (
        .clk(clk),.rst(rst),.enable(lut_en),.theta(theta_reg),
        .sin_q(lut_sin),.cos_q(lut_cos),.valid(lut_valid)
    );
    wire mul_start = (state == ST_MUL_START);
    wire [15:0] mul_done,mul_ov,mul_inex;
    wire signed [31:0] product [0:15];
    wire signed [32:0] y_sum [0:3],z_sum [0:3];
    wire [3:0] y_over,z_over;
    genvar g,k;
    generate
        for(g=0;g<4;g=g+1)
        begin : Gen_Vector
            for(k=0;k<4;k=k+1)
            begin : Gen_Mul
                wire signed [31:0] ma = (k==0 || k==2) ? y_reg[g] : z_reg[g];
                wire signed [31:0] mb = (k==0 || k==3) ? cosine_reg : sine_reg;
                mul_q_fixed_parallel #(
                    .WIDTH(32),.FRAC_BITS(16),
                    .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN),.SATURATE(1)
                ) u_mul (
                    .clk(clk),.rst(rst),.start(mul_start),.a(ma),.b(mb),
                    .busy(),.done(mul_done[g*4+k]),
                    .result(product[g*4+k]),.full_product(),
                    .overflow(mul_ov[g*4+k]),.inexact(mul_inex[g*4+k])
                );
            end
            assign y_sum[g] = $signed({product[g*4][31],product[g*4]}) -
                              $signed({product[g*4+1][31],product[g*4+1]});
            assign z_sum[g] = $signed({product[g*4+2][31],product[g*4+2]}) +
                              $signed({product[g*4+3][31],product[g*4+3]});
            assign y_over[g] = (y_sum[g][32] != y_sum[g][31]);
            assign z_over[g] = (z_sum[g][32] != z_sum[g][31]);
        end
    endgenerate

    function [31:0] saturate32;
        input signed [32:0] value;
        begin
            if (value[32] != value[31])
                saturate32 = value[32] ? 32'h8000_0000 : 32'h7FFF_FFFF;
            else
                saturate32 = value[31:0];
        end
    endfunction

    integer j;
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            state<=ST_IDLE;
            theta_reg<=0;
            sine_reg<=0;
            cosine_reg<=0;
            done<=0;
            overflow<=0;
            inexact<=0;
            zero_angle<=0;
            v1x_Rot<=0; v1y_Rot<=0; v1z_Rot<=0;
            v2x_Rot<=0; v2y_Rot<=0; v2z_Rot<=0;
            v3x_Rot<=0; v3y_Rot<=0; v3z_Rot<=0;
            normal_x_Rot<=0; normal_y_Rot<=0; normal_z_Rot<=0;
            for(j=0;j<4;j=j+1)
            begin
                x_reg[j]<=0; y_reg[j]<=0; z_reg[j]<=0;
            end
        end
        else
        begin
            done<=0;
            case(state)
                ST_IDLE:
                begin
                    if(start)
                    begin
                        theta_reg<=theta;
                        zero_angle<=(theta==10'd0);
                        overflow<=0;
                        inexact<=0;
                        x_reg[0]<=v1x; y_reg[0]<=v1y; z_reg[0]<=v1z;
                        x_reg[1]<=v2x; y_reg[1]<=v2y; z_reg[1]<=v2z;
                        x_reg[2]<=v3x; y_reg[2]<=v3y; z_reg[2]<=v3z;
                        x_reg[3]<=normal_x; y_reg[3]<=normal_y; z_reg[3]<=normal_z;
                        v1x_Rot<=v1x;
                        v2x_Rot<=v2x;
                        v3x_Rot<=v3x;
                        normal_x_Rot<=normal_x;
                        state<=ST_LUT_START;
                    end
                end
                ST_LUT_START: state<=ST_LUT_WAIT;
                ST_LUT_WAIT:
                begin
                    if(lut_valid)
                    begin
                        sine_reg<=lut_sin;
                        cosine_reg<=lut_cos;
                        state<=ST_PREP;
                    end
                end
                ST_PREP:
                begin
                    if(zero_angle)
                    begin
                        v1y_Rot<=y_reg[0]; v1z_Rot<=z_reg[0];
                        v2y_Rot<=y_reg[1]; v2z_Rot<=z_reg[1];
                        v3y_Rot<=y_reg[2]; v3z_Rot<=z_reg[2];
                        normal_y_Rot<=y_reg[3]; normal_z_Rot<=z_reg[3];
                        done<=1;
                        state<=ST_IDLE;
                    end
                    else state<=ST_MUL_START;
                end
                ST_MUL_START: state<=ST_MUL_WAIT;
                ST_MUL_WAIT:
                begin
                    if (&mul_done)
                    begin
                        v1y_Rot<=saturate32(y_sum[0]); v1z_Rot<=saturate32(z_sum[0]);
                        v2y_Rot<=saturate32(y_sum[1]); v2z_Rot<=saturate32(z_sum[1]);
                        v3y_Rot<=saturate32(y_sum[2]); v3z_Rot<=saturate32(z_sum[2]);
                        normal_y_Rot<=saturate32(y_sum[3]);
                        normal_z_Rot<=saturate32(z_sum[3]);
                        overflow<= (|mul_ov) | (|y_over) | (|z_over);
                        inexact<=|mul_inex;
                        done<=1;
                        state<=ST_IDLE;
                    end
                end
                default: state<=ST_IDLE;
            endcase
        end
    end
endmodule
