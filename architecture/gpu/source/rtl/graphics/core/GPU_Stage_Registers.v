// Bancos de registros entre estagios. Apenas armazenamento, sem FSM.
// Todos os dados sao capturados por enables produzidos pelo GPU_Command_Controller.
// Registradores intermediários entre os estágios
module GPU_Stage_Registers
    (
        input clk,
        input rst,
        input capture_input,
        input capture_vertex,
        input capture_packet,
        input setup_valid,
        input [9:0] theta,
        input signed [31:0] v1x,
        input signed [31:0] v1y,
        input signed [31:0] v1z,
        input signed [31:0] v2x,
        input signed [31:0] v2y,
        input signed [31:0] v2z,
        input signed [31:0] v3x,
        input signed [31:0] v3y,
        input signed [31:0] v3z,
        input signed [31:0] normal_x,
        input signed [31:0] normal_y,
        input signed [31:0] normal_z,
        input signed [31:0] light_x,
        input signed [31:0] light_y,
        input signed [31:0] light_z,
        input signed [31:0] u0,
        input signed [31:0] v0,
        input signed [31:0] u1,
        input signed [31:0] v1,
        input signed [31:0] u2,
        input signed [31:0] v2,
        output reg [9:0] input_theta,
        output reg signed [31:0] input_v1x,
        output reg signed [31:0] input_v1y,
        output reg signed [31:0] input_v1z,
        output reg signed [31:0] input_v2x,
        output reg signed [31:0] input_v2y,
        output reg signed [31:0] input_v2z,
        output reg signed [31:0] input_v3x,
        output reg signed [31:0] input_v3y,
        output reg signed [31:0] input_v3z,
        output reg signed [31:0] input_nx,
        output reg signed [31:0] input_ny,
        output reg signed [31:0] input_nz,
        output reg signed [31:0] input_lx,
        output reg signed [31:0] input_ly,
        output reg signed [31:0] input_lz,
        output reg signed [31:0] input_u0,
        output reg signed [31:0] input_v0,
        output reg signed [31:0] input_u1,
        output reg signed [31:0] input_v1,
        output reg signed [31:0] input_u2,
        output reg signed [31:0] input_v2,
        output reg signed [31:0] r_v1x,
        output reg signed [31:0] r_v1y,
        output reg signed [31:0] r_v1z,
        output reg signed [31:0] r_v2x,
        output reg signed [31:0] r_v2y,
        output reg signed [31:0] r_v2z,
        output reg signed [31:0] r_v3x,
        output reg signed [31:0] r_v3y,
        output reg signed [31:0] r_v3z,
        output reg signed [31:0] r_nx,
        output reg signed [31:0] r_ny,
        output reg signed [31:0] r_nz,
        output reg signed [31:0] r_lx,
        output reg signed [31:0] r_ly,
        output reg signed [31:0] r_lz,
        output reg signed [31:0] r_u0,
        output reg signed [31:0] r_v0,
        output reg signed [31:0] r_u1,
        output reg signed [31:0] r_v1,
        output reg signed [31:0] r_u2,
        output reg signed [31:0] r_v2,
        output reg packet_valid,
        output reg signed [66:0] packet_F_AB,
        output reg signed [66:0] packet_dx_AB,
        output reg signed [66:0] packet_dy_AB,
        output reg signed [66:0] packet_F_BC,
        output reg signed [66:0] packet_dx_BC,
        output reg signed [66:0] packet_dy_BC,
        output reg signed [66:0] packet_F_CA,
        output reg signed [66:0] packet_dx_CA,
        output reg signed [66:0] packet_dy_CA,
        output reg signed [66:0] packet_area,
        output reg signed [31:0] packet_bbox_min_x,
        output reg signed [31:0] packet_bbox_max_x,
        output reg signed [31:0] packet_bbox_min_y,
        output reg signed [31:0] packet_bbox_max_y,
        output reg signed [31:0] packet_start_x,
        output reg signed [31:0] packet_start_y,
        output reg packet_tl_ab,
        output reg packet_tl_bc,
        output reg packet_tl_ca,
        output reg [15:0] packet_z0,
        output reg [15:0] packet_z1,
        output reg [15:0] packet_z2,
        output reg signed [31:0] packet_u0,
        output reg signed [31:0] packet_v0,
        output reg signed [31:0] packet_u1,
        output reg signed [31:0] packet_v1,
        output reg signed [31:0] packet_u2,
        output reg signed [31:0] packet_v2,
        output reg [16:0] packet_light,
        input signed [31:0] vs_v1x,
        input signed [31:0] vs_v1y,
        input signed [31:0] vs_v1z,
        input signed [31:0] vs_v2x,
        input signed [31:0] vs_v2y,
        input signed [31:0] vs_v2z,
        input signed [31:0] vs_v3x,
        input signed [31:0] vs_v3y,
        input signed [31:0] vs_v3z,
        input signed [31:0] vs_nx,
        input signed [31:0] vs_ny,
        input signed [31:0] vs_nz,
        input signed [66:0] ts_F_AB,
        input signed [66:0] ts_dx_AB,
        input signed [66:0] ts_dy_AB,
        input signed [66:0] ts_F_BC,
        input signed [66:0] ts_dx_BC,
        input signed [66:0] ts_dy_BC,
        input signed [66:0] ts_F_CA,
        input signed [66:0] ts_dx_CA,
        input signed [66:0] ts_dy_CA,
        input signed [66:0] ts_area,
        input signed [31:0] ts_bbox_min_x,
        input signed [31:0] ts_bbox_max_x,
        input signed [31:0] ts_bbox_min_y,
        input signed [31:0] ts_bbox_max_y,
        input signed [31:0] ts_start_x,
        input signed [31:0] ts_start_y,
        input ts_tl_ab,
        input ts_tl_bc,
        input ts_tl_ca,
        input [16:0] ts_light_intensity
    );

        function [15:0] depth_to_z16;
            input signed [31:0] z_q16;
                begin
                    if (z_q16 <= 0)
                        begin
                            depth_to_z16 = 16'd0;
                        end
                    else if (z_q16 >= 32'sh00FF_FE00)
                        begin
                            depth_to_z16 = 16'hFFFE;
                        end
                    else
                        begin
                            depth_to_z16 = z_q16[23:8];
                        end
                end
        endfunction

        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        input_theta <= 10'd0;
                        input_v1x <= 32'd0;
                        input_v1y <= 32'd0;
                        input_v1z <= 32'd0;
                        input_v2x <= 32'd0;
                        input_v2y <= 32'd0;
                        input_v2z <= 32'd0;
                        input_v3x <= 32'd0;
                        input_v3y <= 32'd0;
                        input_v3z <= 32'd0;
                        input_nx <= 32'd0;
                        input_ny <= 32'd0;
                        input_nz <= 32'd0;
                        input_lx <= 32'd0;
                        input_ly <= 32'd0;
                        input_lz <= 32'd0;
                        input_u0 <= 32'd0;
                        input_v0 <= 32'd0;
                        input_u1 <= 32'd0;
                        input_v1 <= 32'd0;
                        input_u2 <= 32'd0;
                        input_v2 <= 32'd0;
                        r_v1x <= 32'd0;
                        r_v1y <= 32'd0;
                        r_v1z <= 32'd0;
                        r_v2x <= 32'd0;
                        r_v2y <= 32'd0;
                        r_v2z <= 32'd0;
                        r_v3x <= 32'd0;
                        r_v3y <= 32'd0;
                        r_v3z <= 32'd0;
                        r_nx <= 32'd0;
                        r_ny <= 32'd0;
                        r_nz <= 32'd0;
                        r_lx <= 32'd0;
                        r_ly <= 32'd0;
                        r_lz <= 32'd0;
                        r_u0 <= 32'd0;
                        r_v0 <= 32'd0;
                        r_u1 <= 32'd0;
                        r_v1 <= 32'd0;
                        r_u2 <= 32'd0;
                        r_v2 <= 32'd0;
                        packet_valid <= 1'd0;
                        packet_F_AB <= 67'd0;
                        packet_dx_AB <= 67'd0;
                        packet_dy_AB <= 67'd0;
                        packet_F_BC <= 67'd0;
                        packet_dx_BC <= 67'd0;
                        packet_dy_BC <= 67'd0;
                        packet_F_CA <= 67'd0;
                        packet_dx_CA <= 67'd0;
                        packet_dy_CA <= 67'd0;
                        packet_area <= 67'd0;
                        packet_bbox_min_x <= 32'd0;
                        packet_bbox_max_x <= 32'd0;
                        packet_bbox_min_y <= 32'd0;
                        packet_bbox_max_y <= 32'd0;
                        packet_start_x <= 32'd0;
                        packet_start_y <= 32'd0;
                        packet_tl_ab <= 1'd0;
                        packet_tl_bc <= 1'd0;
                        packet_tl_ca <= 1'd0;
                        packet_z0 <= 16'd0;
                        packet_z1 <= 16'd0;
                        packet_z2 <= 16'd0;
                        packet_u0 <= 32'd0;
                        packet_v0 <= 32'd0;
                        packet_u1 <= 32'd0;
                        packet_v1 <= 32'd0;
                        packet_u2 <= 32'd0;
                        packet_v2 <= 32'd0;
                        packet_light <= 17'd0;
                    end
                else
                    begin
                        if (capture_input)
                            begin
                                input_theta <= theta;
                                input_v1x <= v1x;
                                input_v1y <= v1y;
                                input_v1z <= v1z;
                                input_v2x <= v2x;
                                input_v2y <= v2y;
                                input_v2z <= v2z;
                                input_v3x <= v3x;
                                input_v3y <= v3y;
                                input_v3z <= v3z;
                                input_nx <= normal_x;
                                input_lx <= light_x;
                                input_ny <= normal_y;
                                input_ly <= light_y;
                                input_nz <= normal_z;
                                input_lz <= light_z;
                                input_u0 <= u0;
                                input_v0 <= v0;
                                input_u1 <= u1;
                                input_v1 <= v1;
                                input_u2 <= u2;
                                input_v2 <= v2;
                            end
                        if (capture_vertex)
                            begin
                                r_v1x <= vs_v1x;
                                r_v1y <= vs_v1y;
                                r_v1z <= vs_v1z;
                                r_v2x <= vs_v2x;
                                r_v2y <= vs_v2y;
                                r_v2z <= vs_v2z;
                                r_v3x <= vs_v3x;
                                r_v3y <= vs_v3y;
                                r_v3z <= vs_v3z;
                                r_nx <= vs_nx;
                                r_lx <= input_lx;
                                r_ny <= vs_ny;
                                r_ly <= input_ly;
                                r_nz <= vs_nz;
                                r_lz <= input_lz;
                                r_u0 <= input_u0;
                                r_v0 <= input_v0;
                                r_u1 <= input_u1;
                                r_v1 <= input_v1;
                                r_u2 <= input_u2;
                                r_v2 <= input_v2;
                            end
                        if (capture_packet)
                            begin
                                packet_valid <= setup_valid;
                                packet_light <= ts_light_intensity;
                                packet_area <= ts_area;
                                packet_F_AB <= ts_F_AB;
                                packet_dx_AB <= ts_dx_AB;
                                packet_dy_AB <= ts_dy_AB;
                                packet_F_BC <= ts_F_BC;
                                packet_dx_BC <= ts_dx_BC;
                                packet_dy_BC <= ts_dy_BC;
                                packet_F_CA <= ts_F_CA;
                                packet_dx_CA <= ts_dx_CA;
                                packet_dy_CA <= ts_dy_CA;
                                packet_bbox_min_x <= ts_bbox_min_x;
                                packet_bbox_max_x <= ts_bbox_max_x;
                                packet_bbox_min_y <= ts_bbox_min_y;
                                packet_bbox_max_y <= ts_bbox_max_y;
                                packet_start_x <= ts_start_x;
                                packet_start_y <= ts_start_y;
                                packet_tl_ab <= ts_tl_ab;
                                packet_tl_bc <= ts_tl_bc;
                                packet_tl_ca <= ts_tl_ca;
                                packet_z0 <= depth_to_z16(r_v1z);
                                packet_u0 <= r_u0;
                                packet_v0 <= r_v0;
                                packet_z1 <= depth_to_z16(r_v2z);
                                packet_u1 <= r_u1;
                                packet_v1 <= r_v1;
                                packet_z2 <= depth_to_z16(r_v3z);
                                packet_u2 <= r_u2;
                                packet_v2 <= r_v2;
                            end
                    end
            end

endmodule
