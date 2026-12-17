`timescale 1ns/1ps

// Fase 03: rotaciona XYZ e normal no eixo selecionado; projeta somente XYZ.
// ROTATE_Y=0 conserva a rotacao X original; ROTATE_Y=1 rotaciona em Y.
// CAMERA_Z_Q16 translada SOMENTE a geometria apos a rotacao.
// Com CAMERA_Z_Q16=0 preserva o comportamento dos testes anteriores.
module Vertex_Shader
    #(
        parameter signed [31:0] NEAR_Z = 32'sh0000_1000,
        parameter signed [31:0] CAMERA_Z_Q16 = 32'sd0,
        parameter integer ROUND_NEAREST_EVEN = 1,
        parameter integer ROTATE_Y = 0,
        parameter integer LIVE_TRANSFORM = 0
    )
    (
        input clk,
        input rst,
        input start,
        input [9:0] theta,
        input signed [31:0] camera_z_live,
        input rotate_y_live,
        input signed [31:0] v1x, v1y, v1z,
        input signed [31:0] v2x, v2y, v2z,
        input signed [31:0] v3x, v3y, v3z,
        input signed [31:0] normal_x, normal_y, normal_z,
        output reg signed [31:0] v1x_Out, v1y_Out, v1z_Out,
        output reg signed [31:0] v2x_Out, v2y_Out, v2z_Out,
        output reg signed [31:0] v3x_Out, v3y_Out, v3z_Out,
        output busy,
        output reg done,
        output reg valid,
        output reg invalid_z,
        output reg div_by_zero,
        output reg overflow,
        output reg inexact,
        output reg signed [31:0] normal_x_Out,
        output reg signed [31:0] normal_y_Out,
        output reg signed [31:0] normal_z_Out
    );

        localparam [2:0] ST_IDLE       = 3'd0,
                         ST_ROT_START  = 3'd1,
                         ST_ROT_WAIT   = 3'd2,
                         ST_PROJ_START = 3'd3,
                         ST_PROJ_WAIT  = 3'd4;

        reg [2:0] state;
        reg [9:0] theta_reg;
        reg signed [31:0] camera_z_snapshot;
        reg axis_y_snapshot;
        wire signed [31:0] camera_z_selected;
        assign camera_z_selected = (LIVE_TRANSFORM != 0) ? camera_z_snapshot : CAMERA_Z_Q16;
        reg signed [31:0] x_in [0:2];
        reg signed [31:0] y_in [0:2];
        reg signed [31:0] z_in [0:2];
        reg signed [31:0] nx_in, ny_in, nz_in;
        integer j;

        wire rot_start;
        wire rot_busy, rot_done, rot_ov, rot_inex, rot_zero;
        wire signed [31:0] rx1, ry1, rz1, rx2, ry2, rz2, rx3, ry3, rz3;
        wire signed [31:0] rnx, rny, rnz;
        wire signed [32:0] tz1_full, tz2_full, tz3_full;
        wire signed [31:0] tz1, tz2, tz3;
        wire translation_overflow;
        wire proj_start;
        wire proj_busy, proj_done, proj_valid, proj_invalid_z, proj_div0, proj_ov, proj_inex;
        wire signed [31:0] px1, py1, pz1, px2, py2, pz2, px3, py3, pz3;

        assign busy = (state != ST_IDLE);
        assign rot_start = (state == ST_ROT_START);
        assign proj_start = (state == ST_PROJ_START);

        // Soma com 33 bits: conserva o sinal e detecta overflow da translacao.
        assign tz1_full = $signed({rz1[31], rz1}) + $signed({camera_z_selected[31], camera_z_selected});
        assign tz2_full = $signed({rz2[31], rz2}) + $signed({camera_z_selected[31], camera_z_selected});
        assign tz3_full = $signed({rz3[31], rz3}) + $signed({camera_z_selected[31], camera_z_selected});
        assign tz1 = tz1_full[31:0];
        assign tz2 = tz2_full[31:0];
        assign tz3 = tz3_full[31:0];
        assign translation_overflow = (tz1_full[32] != tz1_full[31]) ||
                                      (tz2_full[32] != tz2_full[31]) ||
                                      (tz3_full[32] != tz3_full[31]);

        Rotation_Axis #(
            .ROTATE_Y(ROTATE_Y),
            .RUNTIME_AXIS(LIVE_TRANSFORM),
            .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN)
        ) u_rotation
            (
                .clk(clk),
                .rst(rst),
                .start(rot_start),
                .theta(theta_reg),
                .rotate_y_live(axis_y_snapshot),
                .v1x(x_in[0]), .v1y(y_in[0]), .v1z(z_in[0]),
                .v2x(x_in[1]), .v2y(y_in[1]), .v2z(z_in[1]),
                .v3x(x_in[2]), .v3y(y_in[2]), .v3z(z_in[2]),
                .normal_x(nx_in),
                .normal_y(ny_in),
                .normal_z(nz_in),
                .v1x_Rot(rx1), .v1y_Rot(ry1), .v1z_Rot(rz1),
                .v2x_Rot(rx2), .v2y_Rot(ry2), .v2z_Rot(rz2),
                .v3x_Rot(rx3), .v3y_Rot(ry3), .v3z_Rot(rz3),
                .normal_x_Rot(rnx),
                .normal_y_Rot(rny),
                .normal_z_Rot(rnz),
                .busy(rot_busy),
                .done(rot_done),
                .overflow(rot_ov),
                .inexact(rot_inex),
                .zero_angle(rot_zero)
            );

        Vertex_Projector #(
            .NEAR_Z(NEAR_Z),
            .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN)
        ) u_projector
            (
                .clk(clk),
                .rst(rst),
                .start(proj_start),
                .v1x(rx1), .v1y(ry1), .v1z(tz1),
                .v2x(rx2), .v2y(ry2), .v2z(tz2),
                .v3x(rx3), .v3y(ry3), .v3z(tz3),
                .v1x_Out(px1), .v1y_Out(py1), .v1z_Out(pz1),
                .v2x_Out(px2), .v2y_Out(py2), .v2z_Out(pz2),
                .v3x_Out(px3), .v3y_Out(py3), .v3z_Out(pz3),
                .busy(proj_busy),
                .done(proj_done),
                .valid(proj_valid),
                .invalid_z(proj_invalid_z),
                .div_by_zero(proj_div0),
                .overflow(proj_ov),
                .inexact(proj_inex)
            );

        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        state <= ST_IDLE;
                        theta_reg <= 10'd0;
                        camera_z_snapshot <= CAMERA_Z_Q16;
                        axis_y_snapshot <= (ROTATE_Y != 0);
                        nx_in <= 32'sd0;
                        ny_in <= 32'sd0;
                        nz_in <= 32'sd0;
                        for (j = 0; j < 3; j = j + 1)
                            begin
                                x_in[j] <= 32'sd0;
                                y_in[j] <= 32'sd0;
                                z_in[j] <= 32'sd0;
                            end
                        done <= 1'b0;
                        valid <= 1'b0;
                        invalid_z <= 1'b0;
                        div_by_zero <= 1'b0;
                        overflow <= 1'b0;
                        inexact <= 1'b0;
                        v1x_Out <= 32'sd0; v1y_Out <= 32'sd0; v1z_Out <= 32'sd0;
                        v2x_Out <= 32'sd0; v2y_Out <= 32'sd0; v2z_Out <= 32'sd0;
                        v3x_Out <= 32'sd0; v3y_Out <= 32'sd0; v3z_Out <= 32'sd0;
                        normal_x_Out <= 32'sd0;
                        normal_y_Out <= 32'sd0;
                        normal_z_Out <= 32'sd0;
                    end
                else
                    begin
                        done <= 1'b0;
                        case (state)
                            ST_IDLE:
                                begin
                                    if (start)
                                        begin
                                            theta_reg <= theta;
                                            if (LIVE_TRANSFORM != 0)
                                                begin
                                                    camera_z_snapshot <= camera_z_live;
                                                    axis_y_snapshot <= rotate_y_live;
                                                end
                                            x_in[0] <= v1x; y_in[0] <= v1y; z_in[0] <= v1z;
                                            x_in[1] <= v2x; y_in[1] <= v2y; z_in[1] <= v2z;
                                            x_in[2] <= v3x; y_in[2] <= v3y; z_in[2] <= v3z;
                                            nx_in <= normal_x;
                                            ny_in <= normal_y;
                                            nz_in <= normal_z;
                                            valid <= 1'b0;
                                            invalid_z <= 1'b0;
                                            div_by_zero <= 1'b0;
                                            overflow <= 1'b0;
                                            inexact <= 1'b0;
                                            state <= ST_ROT_START;
                                        end
                                end
                            ST_ROT_START:
                                begin
                                    state <= ST_ROT_WAIT;
                                end
                            ST_ROT_WAIT:
                                begin
                                    if (rot_done)
                                        begin
                                            normal_x_Out <= rnx;
                                            normal_y_Out <= rny;
                                            normal_z_Out <= rnz;
                                            inexact <= rot_inex;
                                            if (rot_ov || translation_overflow)
                                                begin
                                                    overflow <= 1'b1;
                                                    valid <= 1'b0;
                                                    v1x_Out <= 32'sd0; v1y_Out <= 32'sd0; v1z_Out <= tz1;
                                                    v2x_Out <= 32'sd0; v2y_Out <= 32'sd0; v2z_Out <= tz2;
                                                    v3x_Out <= 32'sd0; v3y_Out <= 32'sd0; v3z_Out <= tz3;
                                                    done <= 1'b1;
                                                    state <= ST_IDLE;
                                                end
                                            else
                                                begin
                                                    state <= ST_PROJ_START;
                                                end
                                        end
                                end
                            ST_PROJ_START:
                                begin
                                    state <= ST_PROJ_WAIT;
                                end
                            ST_PROJ_WAIT:
                                begin
                                    if (proj_done)
                                        begin
                                            v1x_Out <= px1; v1y_Out <= py1; v1z_Out <= pz1;
                                            v2x_Out <= px2; v2y_Out <= py2; v2z_Out <= pz2;
                                            v3x_Out <= px3; v3y_Out <= py3; v3z_Out <= pz3;
                                            normal_x_Out <= rnx;
                                            normal_y_Out <= rny;
                                            normal_z_Out <= rnz;
                                            valid <= proj_valid;
                                            invalid_z <= proj_invalid_z;
                                            div_by_zero <= proj_div0;
                                            overflow <= proj_ov;
                                            inexact <= rot_inex | proj_inex;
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
