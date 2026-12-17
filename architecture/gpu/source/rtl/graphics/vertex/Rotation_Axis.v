// Rotacao em X (modo padrao) ou Y, por permutacao ciclica de coordenadas.
// Rotacao Y: (x,y,z) -> (y,z,x) -> Rotation_X -> (z_rot,x_rot,y_rot).
// Reutiliza o Rotation_X validado, inclusive LUT, Booth, reset e theta=0.
// ROTATE_Y=0 preserva comportamento e testes anteriores.
module Rotation_Axis
    #(
        parameter integer ROTATE_Y = 0,
        parameter integer RUNTIME_AXIS = 0,
        parameter integer ROUND_NEAREST_EVEN = 1
    )
    (
        input clk,
        input rst,
        input start,
        input [9:0] theta,
        input rotate_y_live,
        input signed [31:0] v1x, v1y, v1z,
        input signed [31:0] v2x, v2y, v2z,
        input signed [31:0] v3x, v3y, v3z,
        input signed [31:0] normal_x, normal_y, normal_z,
        output signed [31:0] v1x_Rot, v1y_Rot, v1z_Rot,
        output signed [31:0] v2x_Rot, v2y_Rot, v2z_Rot,
        output signed [31:0] v3x_Rot, v3y_Rot, v3z_Rot,
        output signed [31:0] normal_x_Rot, normal_y_Rot, normal_z_Rot,
        output busy,
        output done,
        output overflow,
        output inexact,
        output zero_angle
    );

        wire signed [31:0] in_0x;
        wire signed [31:0] in_0y;
        wire signed [31:0] in_0z;
        wire signed [31:0] out_0x;
        wire signed [31:0] out_0y;
        wire signed [31:0] out_0z;
        wire signed [31:0] in_1x;
        wire signed [31:0] in_1y;
        wire signed [31:0] in_1z;
        wire signed [31:0] out_1x;
        wire signed [31:0] out_1y;
        wire signed [31:0] out_1z;
        wire signed [31:0] in_2x;
        wire signed [31:0] in_2y;
        wire signed [31:0] in_2z;
        wire signed [31:0] out_2x;
        wire signed [31:0] out_2y;
        wire signed [31:0] out_2z;
        wire signed [31:0] in_3x;
        wire signed [31:0] in_3y;
        wire signed [31:0] in_3z;
        wire signed [31:0] out_3x;
        wire signed [31:0] out_3y;
        wire signed [31:0] out_3z;

        wire axis_input_y;
        wire axis_output_y;
        reg latched_axis_y;
        assign axis_input_y = (RUNTIME_AXIS != 0) ? rotate_y_live : (ROTATE_Y != 0);
        assign axis_output_y = (RUNTIME_AXIS != 0) ? latched_axis_y : (ROTATE_Y != 0);

        // O eixo de SAIDA e capturado junto com a transacao enviada ao
        // Rotation_X. Mesmo que o operador pressione KEY3 durante o calculo,
        // a permutacao de retorno usa o mesmo eixo da entrada.
        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        latched_axis_y <= (ROTATE_Y != 0);
                    end
                else if (start)
                    begin
                        latched_axis_y <= axis_input_y;
                    end
            end

        assign in_0x = axis_input_y ? v1y : v1x;
        assign in_0y = axis_input_y ? v1z : v1y;
        assign in_0z = axis_input_y ? v1x : v1z;
        assign v1x_Rot = axis_output_y ? out_0z : out_0x;
        assign v1y_Rot = axis_output_y ? out_0x : out_0y;
        assign v1z_Rot = axis_output_y ? out_0y : out_0z;

        assign in_1x = axis_input_y ? v2y : v2x;
        assign in_1y = axis_input_y ? v2z : v2y;
        assign in_1z = axis_input_y ? v2x : v2z;
        assign v2x_Rot = axis_output_y ? out_1z : out_1x;
        assign v2y_Rot = axis_output_y ? out_1x : out_1y;
        assign v2z_Rot = axis_output_y ? out_1y : out_1z;

        assign in_2x = axis_input_y ? v3y : v3x;
        assign in_2y = axis_input_y ? v3z : v3y;
        assign in_2z = axis_input_y ? v3x : v3z;
        assign v3x_Rot = axis_output_y ? out_2z : out_2x;
        assign v3y_Rot = axis_output_y ? out_2x : out_2y;
        assign v3z_Rot = axis_output_y ? out_2y : out_2z;

        assign in_3x = axis_input_y ? normal_y : normal_x;
        assign in_3y = axis_input_y ? normal_z : normal_y;
        assign in_3z = axis_input_y ? normal_x : normal_z;
        assign normal_x_Rot = axis_output_y ? out_3z : out_3x;
        assign normal_y_Rot = axis_output_y ? out_3x : out_3y;
        assign normal_z_Rot = axis_output_y ? out_3y : out_3z;

        Rotation_X
            #(
                .ROUND_NEAREST_EVEN(ROUND_NEAREST_EVEN)
            )
            u_rotation_core
                (
                    .clk(clk),
                    .rst(rst),
                    .start(start),
                    .theta(theta),
                    .v1x(in_0x),
                    .v1y(in_0y),
                    .v1z(in_0z),
                    .v2x(in_1x),
                    .v2y(in_1y),
                    .v2z(in_1z),
                    .v3x(in_2x),
                    .v3y(in_2y),
                    .v3z(in_2z),
                    .normal_x(in_3x),
                    .normal_y(in_3y),
                    .normal_z(in_3z),
                    .v1x_Rot(out_0x),
                    .v1y_Rot(out_0y),
                    .v1z_Rot(out_0z),
                    .v2x_Rot(out_1x),
                    .v2y_Rot(out_1y),
                    .v2z_Rot(out_1z),
                    .v3x_Rot(out_2x),
                    .v3y_Rot(out_2y),
                    .v3z_Rot(out_2z),
                    .normal_x_Rot(out_3x),
                    .normal_y_Rot(out_3y),
                    .normal_z_Rot(out_3z),
                    .busy(busy),
                    .done(done),
                    .overflow(overflow),
                    .inexact(inexact),
                    .zero_angle(zero_angle)
                );

endmodule
