`timescale 1ns/1ps

// GPU: raster 60MHz, Z9 M9K, framebuffers SSRAM PHY 110MHz, VGA 40MHz.
// Um pacote de triangulo por start. clear_frame e independente:
// limpar UMA VEZ por quadro, depois enviar todas as faces sem limpar.
// Pipeline: entrada -> REG VS -> REG SETUP -> Raster pipeline -> Pixel Shader pipeline.
// Z16 Q8.8 de camera quantizado para Z9 interno (saturacao em 510).
// UV sao afins, sem correcao de perspectiva (intencional).
module GPU
    #(
        parameter signed [31:0] CAMERA_Z_Q16 = 32'sd0,
        parameter integer ROTATE_Y = 0,
        parameter integer LIVE_TRANSFORM = 0,
        parameter integer EXTERNAL_PHY = 0,
        parameter integer COMMON_FIFO_RESET = 0,
        parameter integer RASTER_LANES = 8
    )(
        input clk,
        input clk_vga,
        input clk_mem,
        input [1:0] diag_mode,
        input diag_boot_done_mem,
        input [19:0] diag_boot_words_copied,
        output [31:0] diag_engine_counts,
        output [31:0] diag_arbit_counts,
        input rst_mem,
        input fifo_reset_n,
        input frame_complete,
        output frame_swapped,
        output video_underflow,
        output mem_fault,
        input rst,
        input rst_vga,
        input clear_frame,
        input start,
        input [9:0] theta,
        input [4:0] model_select,
        input light_override_valid,
        input [16:0] light_override_intensity,
        input signed [31:0] camera_z_live,
        input rotate_y_live,
        input signed [31:0] v1x, v1y, v1z,
        input signed [31:0] v2x, v2y, v2z,
        input signed [31:0] v3x, v3y, v3z,
        input signed [31:0] u0, u1, u2,
        input signed [31:0] v0, v1, v2,
        input signed [31:0] normal_x, normal_y, normal_z,
        input signed [31:0] light_x, light_y, light_z,
        output ready,
        output busy,
        output done,
        output draw_valid,
        output vga_hsync,
        output vga_vsync,
        output [7:0] vga_rgb332,
        output [10:0] vga_pixel_x,
        output [9:0] vga_pixel_y,
        output vga_pixel_active,
        // Interface fisica SSRAM compartilhada com Flash na DE2i-150.
        output ssram_clk,
        output [18:0] ssram_addr,
        inout [31:0] ssram_dq,
        input [31:0] phy_rdata,
        output [31:0] phy_wdata,
        output phy_drive,
        output [1:0] ssram_ce_n,
        output ssram_oe_n,
        output ssram_we_n,
        output ssram_adsc_n,
        output ssram_adsp_n,
        output ssram_adv_n,
        output ssram_gw_n,
        output [3:0] ssram_be_n,
        output flash_ce_n,
        output flash_oe_n,
        output flash_we_n,
        output flash_rst_n,
        output flash_wp_n,
        input asset_b_req_valid,output asset_b_req_ready,input asset_b_req_write,
        input [19:0] asset_b_req_addr,input [31:0] asset_b_req_wdata,
        output asset_b_rsp_valid,output [31:0] asset_b_rsp_rdata,
        input asset_d_req_valid,output asset_d_req_ready,
        input [19:0] asset_d_req_addr,output asset_d_rsp_valid,
        output [31:0] asset_d_rsp_rdata,
        input asset_tex_wr_en,input [11:0] asset_tex_wr_addr,
        input [31:0] asset_tex_wr_data,
        output z_fault,
        output [7:0] profile_gpu_events,
        output profile_group_launch,
        output [RASTER_LANES-1:0] profile_coverage,
        output [2:0] profile_mem_events
    );

        // Esta integracao suporta apenas o caminho de assets e raster pipeline.
        localparam integer USE_BOOT_SYSTEM = 1;
        localparam integer USE_INCREMENTAL_ZUV = 1;
        localparam integer PIPELINED_RASTER = 1;


        // Datapath estrutural: controle e registradores sao modulos independentes.
        wire capture_input;
        wire capture_vertex;
        wire capture_packet;
        wire packet_setup_valid, profile_drain, profile_overlap, profile_attr_wait;

        // Snapshot da transacao de entrada.
        wire [9:0] input_theta;
        wire signed [31:0] input_v1x, input_v1y, input_v1z;
        wire signed [31:0] input_v2x, input_v2y, input_v2z;
        wire signed [31:0] input_v3x, input_v3y, input_v3z;
        wire signed [31:0] input_nx, input_ny, input_nz;
        wire signed [31:0] input_lx, input_ly, input_lz;
        wire signed [31:0] input_u0, input_v0, input_u1, input_v1, input_u2, input_v2;

        // Todos os sinais de ligacao sao declarados ANTES das instancias.
        wire vertex_start, vertex_busy, vertex_done, vertex_valid;
        wire vertex_invalid_z, vertex_div_zero, vertex_overflow, vertex_inexact;
        wire signed [31:0] vs_v1x, vs_v1y, vs_v1z;
        wire signed [31:0] vs_v2x, vs_v2y, vs_v2z;
        wire signed [31:0] vs_v3x, vs_v3y, vs_v3z;
        wire signed [31:0] vs_nx, vs_ny, vs_nz;

        // Registrador entre Vertex Shader e Triangle Setup.
        wire signed [31:0] r_v1x, r_v1y, r_v1z;
        wire signed [31:0] r_v2x, r_v2y, r_v2z;
        wire signed [31:0] r_v3x, r_v3y, r_v3z;
        wire signed [31:0] r_nx, r_ny, r_nz;
        wire signed [31:0] r_lx, r_ly, r_lz;
        wire signed [31:0] r_u0, r_v0;
        wire signed [31:0] r_u1, r_v1;
        wire signed [31:0] r_u2, r_v2;

        wire setup_start, setup_busy, setup_done, setup_valid;
        wire signed [32:0] ts_A_AB, ts_B_AB;
        wire signed [64:0] ts_C_AB;
        wire signed [66:0] ts_F_AB, ts_dx_AB, ts_dy_AB;
        wire signed [32:0] ts_A_BC, ts_B_BC;
        wire signed [64:0] ts_C_BC;
        wire signed [66:0] ts_F_BC, ts_dx_BC, ts_dy_BC;
        wire signed [32:0] ts_A_CA, ts_B_CA;
        wire signed [64:0] ts_C_CA;
        wire signed [66:0] ts_F_CA, ts_dx_CA, ts_dy_CA;
        wire signed [31:0] ts_bbox_min_x, ts_bbox_max_x, ts_bbox_min_y, ts_bbox_max_y;
        wire signed [31:0] ts_start_x, ts_start_y;
        wire ts_tl_ab, ts_tl_bc, ts_tl_ca;
        wire [16:0] ts_light_intensity;
        wire signed [66:0] ts_area;

        // Registrador entre Triangle Setup e Raster Core.
        wire attr_valid;
        wire signed [66:0] attr_F_AB, attr_dx_AB, attr_dy_AB;
        wire signed [66:0] attr_F_BC, attr_dx_BC, attr_dy_BC;
        wire signed [66:0] attr_F_CA, attr_dx_CA, attr_dy_CA;
        wire signed [66:0] attr_area;
        wire signed [31:0] attr_bbox_min_x, attr_bbox_max_x;
        wire signed [31:0] attr_bbox_min_y, attr_bbox_max_y;
        wire signed [31:0] attr_start_x, attr_start_y;
        wire attr_tl_ab, attr_tl_bc, attr_tl_ca;
        wire [15:0] attr_z0, attr_z1, attr_z2;
        wire signed [31:0] attr_u0, attr_v0;
        wire signed [31:0] attr_u1, attr_v1;
        wire signed [31:0] attr_u2, attr_v2;
        wire [16:0] attr_light;

        reg packet_valid;
        reg signed [66:0] packet_F_AB, packet_dx_AB, packet_dy_AB;
        reg signed [66:0] packet_F_BC, packet_dx_BC, packet_dy_BC;
        reg signed [66:0] packet_F_CA, packet_dx_CA, packet_dy_CA;
        reg signed [66:0] packet_area;
        reg signed [31:0] packet_bbox_min_x, packet_bbox_max_x;
        reg signed [31:0] packet_bbox_min_y, packet_bbox_max_y;
        reg signed [31:0] packet_start_x, packet_start_y;
        reg packet_tl_ab, packet_tl_bc, packet_tl_ca;
        reg [15:0] packet_z0, packet_z1, packet_z2;
        reg signed [31:0] packet_u0, packet_v0;
        reg signed [31:0] packet_u1, packet_v1;
        reg signed [31:0] packet_u2, packet_v2;
        reg [16:0] packet_light;

        wire attr_done,attr_error,attr_start,capture_raster,attr_packet_valid,profile_attr_active;
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
            begin
                packet_valid<=0;
                packet_F_AB<=0;
                packet_dx_AB<=0;
                packet_dy_AB<=0;
                packet_F_BC<=0;
                packet_dx_BC<=0;
                packet_dy_BC<=0;
                packet_F_CA<=0;
                packet_dx_CA<=0;
                packet_dy_CA<=0;
                packet_area<=0;
                packet_bbox_min_x<=0;
                packet_bbox_max_x<=0;
                packet_bbox_min_y<=0;
                packet_bbox_max_y<=0;
                packet_start_x<=0;
                packet_start_y<=0;
                packet_tl_ab<=0;
                packet_tl_bc<=0;
                packet_tl_ca<=0;
                packet_z0<=0;
                packet_z1<=0;
                packet_z2<=0;
                packet_u0<=0;
                packet_v0<=0;
                packet_u1<=0;
                packet_v1<=0;
                packet_u2<=0;
                packet_v2<=0;
                packet_light<=0;
            end
            else if (capture_raster)
            begin
                packet_valid<=attr_packet_valid;
                packet_F_AB<=attr_F_AB;
                packet_dx_AB<=attr_dx_AB;
                packet_dy_AB<=attr_dy_AB;
                packet_F_BC<=attr_F_BC;
                packet_dx_BC<=attr_dx_BC;
                packet_dy_BC<=attr_dy_BC;
                packet_F_CA<=attr_F_CA;
                packet_dx_CA<=attr_dx_CA;
                packet_dy_CA<=attr_dy_CA;
                packet_area<=attr_area;
                packet_bbox_min_x<=attr_bbox_min_x;
                packet_bbox_max_x<=attr_bbox_max_x;
                packet_bbox_min_y<=attr_bbox_min_y;
                packet_bbox_max_y<=attr_bbox_max_y;
                packet_start_x<=attr_start_x;
                packet_start_y<=attr_start_y;
                packet_tl_ab<=attr_tl_ab;
                packet_tl_bc<=attr_tl_bc;
                packet_tl_ca<=attr_tl_ca;
                packet_z0<=attr_z0;
                packet_z1<=attr_z1;
                packet_z2<=attr_z2;
                packet_u0<=attr_u0;
                packet_v0<=attr_v0;
                packet_u1<=attr_u1;
                packet_v1<=attr_v1;
                packet_u2<=attr_u2;
                packet_v2<=attr_v2;
                packet_light<=attr_light;
            end
        end

        // Raster, memoria Z e protocolo de grupos.
        wire raster_start, raster_busy, raster_done;
        wire rs_group_valid, rs_group_ready;
        wire z_clear_start, z_clear_busy, z_clear_done, z_ready;
        wire z_rd_en, z_wr_en;
        wire z_rd_ready, z_wr_ready;
        wire z_rd_rsp_valid, z_wr_rsp_valid;
        wire z_rd_error, z_wr_error;
        wire [16:0] z_rd_addr, z_wr_addr;

        // Controle do handshake e intensidade do Pixel Shader.
        wire pixel_stage_valid;
        wire [16:0] px_light;
        wire pixel_stage_ready, pixel_group_ready, pixel_busy;

        // Textura, framebuffer e VGA.
        wire fb_wr_en, fb_wr_ready;
        wire [16:0] fb_wr_addr;
        localparam integer ACTIVE_LANES=(PIPELINED_RASTER && USE_BOOT_SYSTEM && USE_INCREMENTAL_ZUV) ? RASTER_LANES : 4;
        wire [8*ACTIVE_LANES-1:0] fb_wr_data;
        wire [ACTIVE_LANES-1:0] fb_wr_mask;
        wire fb_clear_start, fb_clear_busy, fb_clear_done, fb_ready;

        // O controlador de video fornece ready conforme a FIFO.
        assign fb_wr_ready = fb_ready;

        // Soma de area separada: GPU permanece totalmente estrutural.
        GPU_Triangle_Area u_triangle_area
            (
                .C_AB(ts_C_AB),
                .C_BC(ts_C_BC),
                .C_CA(ts_C_CA),
                .area(ts_area)
            );

        reg light_override_valid_reg;
        reg [16:0] light_override_intensity_reg;
        reg setup_light_override_valid;
        reg [16:0] setup_light_override_intensity;
        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin setup_light_override_valid<=0; setup_light_override_intensity<=0; end
                else if (capture_vertex)
                    begin
                        setup_light_override_valid<=light_override_valid_reg;
                        setup_light_override_intensity<=light_override_intensity_reg;
                    end
            end
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
            begin
                light_override_valid_reg <= 1'b0;
                light_override_intensity_reg <= 17'd0;
            end
            else if (capture_input)
            begin
                // In TBs legados, entrada nova nao ligada nao habilita override.
                if (light_override_valid)
                    light_override_valid_reg <= 1'b1;
                else
                    light_override_valid_reg <= 1'b0;
                light_override_intensity_reg <= light_override_intensity;
            end
        end

        GPU_Command_Controller #(.EARLY_ATTR(1),.OVERLAP_CLEAR(1)) u_pipeline_ctrl
            (
                .clk(clk),
                .rst(rst),
                .clear_frame(clear_frame),
                .start(start),
                .z_ready(z_ready),
                .fb_ready(fb_ready),
                .z_clear_busy(z_clear_busy),
                .fb_clear_busy(fb_clear_busy),
                .vertex_done(vertex_done),
                .vertex_valid(vertex_valid),
                .vertex_invalid_z(vertex_invalid_z),
                .vertex_overflow(vertex_overflow),
                .vertex_div_zero(vertex_div_zero),
                .setup_done(setup_done),
                .setup_valid(setup_valid),
                .raster_done(raster_done),
                .pixel_stage_valid(pixel_stage_valid),
                .pixel_busy(pixel_busy),
                .pixel_stage_ready(pixel_stage_ready),
                .ready(ready),
                .busy(busy),
                .done(done),
                .draw_valid(draw_valid),
                .vertex_start(vertex_start),
                .setup_start(setup_start),
                .raster_start(raster_start),
                .z_clear_start(z_clear_start),
                .fb_clear_start(fb_clear_start),
                .rs_group_ready(rs_group_ready),
                .capture_input(capture_input),
                .capture_vertex(capture_vertex),
                .capture_packet(capture_packet),
                .packet_setup_valid(packet_setup_valid),
                .profile_drain(profile_drain),.profile_overlap(profile_overlap),
                .attr_done(attr_done),.attr_error(attr_error),.attr_start(attr_start),
                .capture_raster(capture_raster),.attr_packet_valid(attr_packet_valid),.profile_attr_active(profile_attr_active)
            );

        GPU_Stage_Registers u_stage_regs
            (
                .clk(clk),
                .rst(rst),
                .capture_input(capture_input),
                .capture_vertex(capture_vertex),
                .capture_packet(capture_packet),
                .setup_valid(packet_setup_valid),
                .theta(theta),
                .v1x(v1x),
                .v1y(v1y),
                .v1z(v1z),
                .v2x(v2x),
                .v2y(v2y),
                .v2z(v2z),
                .v3x(v3x),
                .v3y(v3y),
                .v3z(v3z),
                .normal_x(normal_x),
                .normal_y(normal_y),
                .normal_z(normal_z),
                .light_x(light_x),
                .light_y(light_y),
                .light_z(light_z),
                .u0(u0),
                .v0(v0),
                .u1(u1),
                .v1(v1),
                .u2(u2),
                .v2(v2),
                .input_theta(input_theta),
                .input_v1x(input_v1x),
                .input_v1y(input_v1y),
                .input_v1z(input_v1z),
                .input_v2x(input_v2x),
                .input_v2y(input_v2y),
                .input_v2z(input_v2z),
                .input_v3x(input_v3x),
                .input_v3y(input_v3y),
                .input_v3z(input_v3z),
                .input_nx(input_nx),
                .input_ny(input_ny),
                .input_nz(input_nz),
                .input_lx(input_lx),
                .input_ly(input_ly),
                .input_lz(input_lz),
                .input_u0(input_u0),
                .input_v0(input_v0),
                .input_u1(input_u1),
                .input_v1(input_v1),
                .input_u2(input_u2),
                .input_v2(input_v2),
                .r_v1x(r_v1x),
                .r_v1y(r_v1y),
                .r_v1z(r_v1z),
                .r_v2x(r_v2x),
                .r_v2y(r_v2y),
                .r_v2z(r_v2z),
                .r_v3x(r_v3x),
                .r_v3y(r_v3y),
                .r_v3z(r_v3z),
                .r_nx(r_nx),
                .r_ny(r_ny),
                .r_nz(r_nz),
                .r_lx(r_lx),
                .r_ly(r_ly),
                .r_lz(r_lz),
                .r_u0(r_u0),
                .r_v0(r_v0),
                .r_u1(r_u1),
                .r_v1(r_v1),
                .r_u2(r_u2),
                .r_v2(r_v2),
                .packet_valid(attr_valid),
                .packet_F_AB(attr_F_AB),
                .packet_dx_AB(attr_dx_AB),
                .packet_dy_AB(attr_dy_AB),
                .packet_F_BC(attr_F_BC),
                .packet_dx_BC(attr_dx_BC),
                .packet_dy_BC(attr_dy_BC),
                .packet_F_CA(attr_F_CA),
                .packet_dx_CA(attr_dx_CA),
                .packet_dy_CA(attr_dy_CA),
                .packet_area(attr_area),
                .packet_bbox_min_x(attr_bbox_min_x),
                .packet_bbox_max_x(attr_bbox_max_x),
                .packet_bbox_min_y(attr_bbox_min_y),
                .packet_bbox_max_y(attr_bbox_max_y),
                .packet_start_x(attr_start_x),
                .packet_start_y(attr_start_y),
                .packet_tl_ab(attr_tl_ab),
                .packet_tl_bc(attr_tl_bc),
                .packet_tl_ca(attr_tl_ca),
                .packet_z0(attr_z0),
                .packet_z1(attr_z1),
                .packet_z2(attr_z2),
                .packet_u0(attr_u0),
                .packet_v0(attr_v0),
                .packet_u1(attr_u1),
                .packet_v1(attr_v1),
                .packet_u2(attr_u2),
                .packet_v2(attr_v2),
                .packet_light(attr_light),
                .vs_v1x(vs_v1x),
                .vs_v1y(vs_v1y),
                .vs_v1z(vs_v1z),
                .vs_v2x(vs_v2x),
                .vs_v2y(vs_v2y),
                .vs_v2z(vs_v2z),
                .vs_v3x(vs_v3x),
                .vs_v3y(vs_v3y),
                .vs_v3z(vs_v3z),
                .vs_nx(vs_nx),
                .vs_ny(vs_ny),
                .vs_nz(vs_nz),
                .ts_F_AB(ts_F_AB),
                .ts_dx_AB(ts_dx_AB),
                .ts_dy_AB(ts_dy_AB),
                .ts_F_BC(ts_F_BC),
                .ts_dx_BC(ts_dx_BC),
                .ts_dy_BC(ts_dy_BC),
                .ts_F_CA(ts_F_CA),
                .ts_dx_CA(ts_dx_CA),
                .ts_dy_CA(ts_dy_CA),
                .ts_area(ts_area),
                .ts_bbox_min_x(ts_bbox_min_x),
                .ts_bbox_max_x(ts_bbox_max_x),
                .ts_bbox_min_y(ts_bbox_min_y),
                .ts_bbox_max_y(ts_bbox_max_y),
                .ts_start_x(ts_start_x),
                .ts_start_y(ts_start_y),
                .ts_tl_ab(ts_tl_ab),
                .ts_tl_bc(ts_tl_bc),
                .ts_tl_ca(ts_tl_ca),
                .ts_light_intensity(ts_light_intensity)
            );

        Vertex_Shader #(
            .CAMERA_Z_Q16(CAMERA_Z_Q16),
            .ROTATE_Y(ROTATE_Y),
            .LIVE_TRANSFORM(LIVE_TRANSFORM)
        ) u_vertex_shader
            (
                .clk(clk),
                .rst(rst),
                .start(vertex_start),
                .theta(input_theta),
                .camera_z_live(camera_z_live),
                .rotate_y_live(rotate_y_live),
                .v1x(input_v1x),
                .v1y(input_v1y),
                .v1z(input_v1z),
                .v2x(input_v2x),
                .v2y(input_v2y),
                .v2z(input_v2z),
                .v3x(input_v3x),
                .v3y(input_v3y),
                .v3z(input_v3z),
                .normal_x(input_nx),
                .normal_y(input_ny),
                .normal_z(input_nz),
                .v1x_Out(vs_v1x),
                .v1y_Out(vs_v1y),
                .v1z_Out(vs_v1z),
                .v2x_Out(vs_v2x),
                .v2y_Out(vs_v2y),
                .v2z_Out(vs_v2z),
                .v3x_Out(vs_v3x),
                .v3y_Out(vs_v3y),
                .v3z_Out(vs_v3z),
                .normal_x_Out(vs_nx),
                .normal_y_Out(vs_ny),
                .normal_z_Out(vs_nz),
                .busy(vertex_busy),
                .done(vertex_done),
                .valid(vertex_valid),
                .invalid_z(vertex_invalid_z),
                .div_by_zero(vertex_div_zero),
                .overflow(vertex_overflow),
                .inexact(vertex_inexact)
            );

        Triangle_Setup u_triangle_setup
            (
                .clk(clk),
                .rst(rst),
                .start(setup_start),
                .light_override_valid(setup_light_override_valid),
                .light_override_intensity(setup_light_override_intensity),
                .v1x(r_v1x),
                .v1y(r_v1y),
                .v2x(r_v2x),
                .v2y(r_v2y),
                .v3x(r_v3x),
                .v3y(r_v3y),
                .normal_x(r_nx),
                .normal_y(r_ny),
                .normal_z(r_nz),
                .light_x(r_lx),
                .light_y(r_ly),
                .light_z(r_lz),
                .A_AB(ts_A_AB),
                .B_AB(ts_B_AB),
                .C_AB(ts_C_AB),
                .A_BC(ts_A_BC),
                .B_BC(ts_B_BC),
                .C_BC(ts_C_BC),
                .A_CA(ts_A_CA),
                .B_CA(ts_B_CA),
                .C_CA(ts_C_CA),
                .F_start_AB(ts_F_AB),
                .F_start_BC(ts_F_BC),
                .F_start_CA(ts_F_CA),
                .step_x_AB(ts_dx_AB),
                .step_y_AB(ts_dy_AB),
                .step_x_BC(ts_dx_BC),
                .step_y_BC(ts_dy_BC),
                .step_x_CA(ts_dx_CA),
                .step_y_CA(ts_dy_CA),
                .bbox_min_x(ts_bbox_min_x),
                .bbox_max_x(ts_bbox_max_x),
                .bbox_min_y(ts_bbox_min_y),
                .bbox_max_y(ts_bbox_max_y),
                .start_corner_x(ts_start_x),
                .start_corner_y(ts_start_y),
                .is_top_left_AB(ts_tl_ab),
                .is_top_left_BC(ts_tl_bc),
                .is_top_left_CA(ts_tl_ca),
                .light_intensity(ts_light_intensity),
                .busy(setup_busy),
                .done(setup_done),
                .valid(setup_valid)
            );

        wire [16:0] px_light_fill;
        Model_Light_Fill u_model_light_fill
        (
            .model_id(model_select),
            .intensity_in(px_light),
            .intensity_out(px_light_fill)
        );
        // Raster remains ordered; VS and setup can process subsequent triangles.
        assign profile_gpu_events = {profile_overlap,fb_wr_en && !fb_wr_ready,profile_drain,
            raster_busy && !profile_attr_wait,(profile_attr_wait || profile_attr_active),setup_busy,vertex_busy,
            z_clear_busy || fb_clear_busy || z_clear_start || fb_clear_start};
        generate if(PIPELINED_RASTER && USE_BOOT_SYSTEM && USE_INCREMENTAL_ZUV)
        begin : Gen_Pipelined_Raster
            wire [9:0] group_x,group_y;
            wire [ACTIVE_LANES-1:0] group_mask;
            wire [32*ACTIVE_LANES-1:0] group_u,group_v;
            wire [16*ACTIVE_LANES-1:0] depth_rd,depth_wr;
            wire [ACTIVE_LANES-1:0] depth_mask,texture_en;
            wire [14*ACTIVE_LANES-1:0] texture_addr;
            wire [8*ACTIVE_LANES-1:0] texture_data;
            assign pixel_stage_valid=1'b0;
            assign pixel_stage_ready=pixel_group_ready;
            assign px_light=packet_light;
            Raster_Pipeline #(.LANES(ACTIVE_LANES),.EARLY_ATTR(1),.OPT_TRAVERSAL(1),.PIPE_Z_READ(1)) u_raster_pipeline
            (
                .clk(clk),.rst(rst),.start(raster_start),.tri_valid(packet_valid),.area_q32(packet_area),
                .z0(packet_z0),.z1(packet_z1),.z2(packet_z2),.u0(packet_u0),.u1(packet_u1),.u2(packet_u2),
                .v0(packet_v0),.v1(packet_v1),.v2(packet_v2),
                .F_start_AB(packet_F_AB),.F_start_BC(packet_F_BC),.F_start_CA(packet_F_CA),
                .step_x_AB(packet_dx_AB),.step_y_AB(packet_dy_AB),.step_x_BC(packet_dx_BC),.step_y_BC(packet_dy_BC),
                .step_x_CA(packet_dx_CA),.step_y_CA(packet_dy_CA),
                .bbox_min_x(packet_bbox_min_x),.bbox_max_x(packet_bbox_max_x),.bbox_min_y(packet_bbox_min_y),.bbox_max_y(packet_bbox_max_y),
                .start_corner_x(packet_start_x),.start_corner_y(packet_start_y),
                .is_top_left_AB(packet_tl_ab),.is_top_left_BC(packet_tl_bc),.is_top_left_CA(packet_tl_ca),
                .pixel_x(group_x),.pixel_y(group_y),.pixel_mask(group_mask),.pixel_u(group_u),.pixel_v(group_v),
                .group_valid(rs_group_valid),.group_ready(rs_group_ready),.busy(raster_busy),.done(raster_done),
                .profile_attr_wait(profile_attr_wait),.profile_group_launch(profile_group_launch),.profile_coverage(profile_coverage),
                .prep_start(attr_start),.prep_valid(attr_valid),.prep_area(attr_area),
                .prep_f_bc(attr_F_BC),.prep_f_ca(attr_F_CA),.prep_dx_bc(attr_dx_BC),.prep_dx_ca(attr_dx_CA),
                .prep_dy_bc(attr_dy_BC),.prep_dy_ca(attr_dy_CA),
                .prep_align(attr_bbox_min_x[16+:$clog2(ACTIVE_LANES)]),.prep_done(attr_done),.prep_error(attr_error),
                .z_ready(z_ready),.z_rd_en(z_rd_en),.z_rd_ready(z_rd_ready),.z_rd_addr(z_rd_addr),
                .z_rd_rsp_valid(z_rd_rsp_valid),.z_rd_data(depth_rd),.z_rd_error(z_rd_error),
                .z_wr_en(z_wr_en),.z_wr_ready(z_wr_ready),.z_wr_addr(z_wr_addr),.z_wr_data(depth_wr),.z_wr_mask(depth_mask),
                .z_wr_rsp_valid(z_wr_rsp_valid),.z_wr_error(z_wr_error),.z_fault(z_fault)
            );
            Z_Buffer_Banked #(.LANES(ACTIVE_LANES)) u_zbuffer
            (
                .clk(clk),.rst(rst),.clear_start(z_clear_start),.clear_busy(z_clear_busy),.clear_done(z_clear_done),.ready(z_ready),
                .rd_req(z_rd_en),.rd_ready(z_rd_ready),.rd_addr(z_rd_addr),.rd_rsp_valid(z_rd_rsp_valid),.rd_data(depth_rd),.rd_error(z_rd_error),
                .wr_req(z_wr_en),.wr_ready(z_wr_ready),.wr_addr(z_wr_addr),.wr_data(depth_wr),.wr_mask(depth_mask),
                .wr_rsp_valid(z_wr_rsp_valid),.wr_error(z_wr_error)
            );
            Pixel_Shader_Pipeline #(.LANES(ACTIVE_LANES)) u_shader
            (
                .clk(clk),.rst(rst),.group_valid(rs_group_valid),.group_ready(pixel_group_ready),
                .pixel_x(group_x),.pixel_y(group_y),.pixel_mask(group_mask),.pixel_u(group_u),.pixel_v(group_v),
                .light_intensity(px_light_fill),.tex_rd_en(texture_en),.tex_rd_addr(texture_addr),.tex_rd_data(texture_data),
                .fb_wr_en(fb_wr_en),.fb_wr_ready(fb_wr_ready),.fb_wr_addr(fb_wr_addr),.fb_wr_data(fb_wr_data),.fb_wr_mask(fb_wr_mask),.busy(pixel_busy)
            );
            Texture_Cache #(.LANES(ACTIVE_LANES)) u_active_texture
            (
                .clk(clk),.rd_en(texture_en),.rd_addr(texture_addr),.rd_data(texture_data),
                .wr_en(asset_tex_wr_en),.wr_addr(asset_tex_wr_addr),.wr_data(asset_tex_wr_data)
            );
        end
        endgenerate

        // Dois bancos RGB332 externos, arbitro e VGA com FIFO.
        SSRAM_Framebuffer_System #(.USE_BOOT_SYSTEM(USE_BOOT_SYSTEM), .EXTERNAL_PHY(EXTERNAL_PHY), .COMMON_FIFO_RESET(COMMON_FIFO_RESET),.PIXEL_LANES(ACTIVE_LANES)) u_external_video
        (
            .clk_gpu(clk),.clk_mem(clk_mem),.clk_vga(clk_vga),
            .diag_mode(diag_mode),
            .diag_boot_done_mem(diag_boot_done_mem),
            .diag_boot_words_copied(diag_boot_words_copied),
            .diag_engine_counts(diag_engine_counts),
            .diag_arbit_counts(diag_arbit_counts),
            .profile_mem_events(profile_mem_events),
            .rst_gpu(rst),.rst_mem(rst_mem),.rst_vga(rst_vga),.fifo_reset_n(fifo_reset_n),
            .fb_clear_start(fb_clear_start),.fb_clear_busy(fb_clear_busy),
            .fb_clear_done(fb_clear_done),.fb_ready(fb_ready),
            .fb_wr_en(fb_wr_en),.fb_wr_addr(fb_wr_addr),
            .fb_wr_data(fb_wr_data),.fb_wr_mask(fb_wr_mask),
            .frame_complete(frame_complete),.frame_swapped(frame_swapped),
            .vga_hsync(vga_hsync),.vga_vsync(vga_vsync),
            .vga_rgb332(vga_rgb332),
            .vga_pixel_x(vga_pixel_x),.vga_pixel_y(vga_pixel_y),
            .vga_pixel_active(vga_pixel_active),
            .video_underflow(video_underflow),.mem_fault(mem_fault),
            .ssram_clk(ssram_clk),.ssram_addr(ssram_addr),.ssram_dq(ssram_dq),
                .phy_rdata(phy_rdata), .phy_wdata(phy_wdata), .phy_drive(phy_drive),
            .ssram_ce_n(ssram_ce_n),.ssram_oe_n(ssram_oe_n),
            .ssram_we_n(ssram_we_n),.ssram_adsc_n(ssram_adsc_n),
            .ssram_adsp_n(ssram_adsp_n),.ssram_adv_n(ssram_adv_n),
            .ssram_gw_n(ssram_gw_n),.ssram_be_n(ssram_be_n),
            .flash_ce_n(flash_ce_n),.flash_oe_n(flash_oe_n),
            .flash_we_n(flash_we_n),.flash_rst_n(flash_rst_n),.flash_wp_n(flash_wp_n),
            .asset_b_req_valid(asset_b_req_valid),.asset_b_req_ready(asset_b_req_ready),
            .asset_b_req_write(asset_b_req_write),
            .asset_b_req_addr(asset_b_req_addr),.asset_b_req_wdata(asset_b_req_wdata),
            .asset_b_rsp_valid(asset_b_rsp_valid),.asset_b_rsp_rdata(asset_b_rsp_rdata),
            .asset_d_req_valid(asset_d_req_valid),.asset_d_req_ready(asset_d_req_ready),
            .asset_d_req_addr(asset_d_req_addr),.asset_d_rsp_valid(asset_d_rsp_valid),
            .asset_d_rsp_rdata(asset_d_rsp_rdata)
        );
endmodule
