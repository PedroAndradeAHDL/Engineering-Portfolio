`timescale 1ns/1ps

// Integracao da cena, streaming de geometria, animacao e GPU estrutural.
// A luz e uma DIRECAO UNITARIA (L_x, L_y, L_z), configuravel pelas portas.
module Scene_Render_System
    #(
        parameter integer ENABLE_BENCHMARK = 0,
        parameter integer FRAME_COUNT = 128,
        parameter [9:0] THETA_STEP = 10'd8,
        parameter integer AUTO_REPEAT = 0,
        parameter integer WAIT_FOR_SWAP = 0,
        parameter signed [31:0] CAMERA_Z_Q16 = 32'sh0008_0000,
        parameter integer ROTATE_Y = 1,
        parameter integer LIVE_CONTROLS = 0,
        parameter integer EXTENDED_CONTROLS = 0,
        parameter integer RASTER_LANES = 8,
        parameter integer EXTERNAL_PHY = 0,
        parameter integer COMMON_FIFO_RESET = 0,
        parameter integer MEM_CLOCK_MHZ = 60,
        parameter integer ANIMATION_TICK_CYCLES = 2500000,
        parameter integer TIME_ROTATION_ENABLE = 0,
        parameter integer ANGLE_TICK_CYCLES = 117188,
        parameter signed [31:0] Z_STEP_Q16 = 32'sh0000_8000,
        parameter signed [31:0] Z_MIN_Q16 = 32'sh0004_0000,
        parameter signed [31:0] Z_MAX_Q16 = 32'sh0010_0000
    )
    (
        input clk,
        input clk_vga,
        input clk_mem,
        input [1:0] diag_mode,
        output [31:0] diag_engine_counts,
        output [31:0] diag_arbit_counts,
        output [31:0] diag448_flash,
        output [31:0] diag448_write,
        output [31:0] diag448_read,
        output [2:0] diag448_seen,
        input [3:0] diag_dma_page,
        output [31:0] diag_dma_gpu_data,
        output [31:0] diag_dma_mem_data,
        input rst_mem,
        input fifo_reset_n,
        input rst,
        input rst_vga,
        input start_run,
        input zoom_out_pulse,
        input zoom_in_pulse,
        input toggle_axis_pulse,
        input toggle_model_pulse,
        input benchmark_mode, input boot_mode_valid,
        input reverse_models,
        input speed_mode,
        output [4:0] model_select_active,
        input signed [31:0] light_x,
        input signed [31:0] light_y,
        input signed [31:0] light_z,
        output [7:0] vga_rgb332,
        output vga_hsync,
        output vga_vsync,
        output [10:0] vga_pixel_x,
        output [9:0] vga_pixel_y,
        output vga_pixel_active,
        output [10:0] profile_events,
        output profile_group_launch,
        output [RASTER_LANES-1:0] profile_coverage,
        output [2:0] profile_mem_events,
        output render_start_pulse,
        output frame_swap_pulse,
        output frame_done,
        output rotation_done,
        output running,
        output [7:0] frame_index,
        output [9:0] theta,
        output [13:0] face_index,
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
        output [21:0] flash_word_addr,
        output boot_ready,
        output boot_error,
        output model_loading,
        output [3:0] boot_error_code,
        output [19:0] boot_words_copied,
        output [19:0] boot_words_mem_diag,
        output [31:0] boot_flash_header,
        output [31:0] fault_expected_data,
        output [31:0] fault_actual_data,
        output [19:0] fault_word_index,
        output [19:0] fault_ssram_addr,
        output z_fault,
        output video_underflow,
        output mem_fault
    );

        // Esta integracao suporta apenas o caminho de assets e raster pipeline.
        localparam integer USE_BOOT_SYSTEM = 1;


        wire gpu_ready;
        wire model_ready;
        wire [13:0] catalog_face_count;
        wire geometry_face_valid;
        wire [223:0] geometry_face_word;
        wire [223:0] geometry_decoded_word;
        wire [127:0] geometry_face_pose;
        wire geometry_face_pose_quad,animation_frame_open,animation_geometry_ready;
        wire [16:0] animation_tick;
        wire gpu_clear_frame;
        wire gpu_start;
        wire use_benchmark = (ENABLE_BENCHMARK != 0) && benchmark_mode;
        // Keep real catalog ID for DMA/stream; neutral ID for presentation-only effects.
        wire [4:0] effect_model = use_benchmark ? 5'd0 : model_select_active;
        wire selected_animated=(effect_model>=5'd21 && effect_model<=5'd24);
        wire [9:0] theta_effective = (effect_model == 5'd24 ||
             (EXTENDED_CONTROLS == 0 && selected_animated)) ? 10'd0 : theta;
        wire geometry_stream_fault;
        wire diag_boot_done_mem;
        wire [19:0] diag_boot_words_mem;
        assign boot_words_mem_diag = diag_boot_words_mem;
        // Preserva o unico pulso de start durante o boot Flash + carregamento DMA.
        reg pending_start;
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
                pending_start <= 1'b0;
            else if (start_run)
                pending_start <= 1'b1;
            else if (running && model_ready)
                pending_start <= 1'b0;
        end
        wire start_scene = (USE_BOOT_SYSTEM != 0) ?
                           (pending_start && model_ready) : start_run;
        wire asset_b_req_valid,asset_b_req_ready,asset_b_rsp_valid,asset_b_req_write;
        wire [31:0] asset_b_rsp_rdata;
        wire [19:0] asset_b_req_addr;
        wire [31:0] asset_b_req_wdata;
        wire asset_d_req_valid,asset_d_req_ready,asset_d_rsp_valid;
        wire [19:0] asset_d_req_addr;
        wire [31:0] asset_d_rsp_rdata;
        wire asset_geom_wr_en;
        wire [13:0] asset_geom_wr_addr;
        wire [223:0] asset_geom_wr_data;
        wire asset_tex_wr_en;
        wire [11:0] asset_tex_wr_addr;
        wire [31:0] asset_tex_wr_data;
        wire boot_flash_ce_n,boot_flash_oe_n,boot_flash_we_n;
        wire boot_flash_rst_n,boot_flash_wp_n;
        wire gpu_flash_ce_n,gpu_flash_oe_n,gpu_flash_we_n;
        wire gpu_flash_rst_n,gpu_flash_wp_n;
        assign flash_ce_n = (USE_BOOT_SYSTEM != 0) ? boot_flash_ce_n : gpu_flash_ce_n;
        assign flash_oe_n = (USE_BOOT_SYSTEM != 0) ? boot_flash_oe_n : gpu_flash_oe_n;
        assign flash_we_n = (USE_BOOT_SYSTEM != 0) ? boot_flash_we_n : gpu_flash_we_n;
        assign flash_rst_n = (USE_BOOT_SYSTEM != 0) ? boot_flash_rst_n : gpu_flash_rst_n;
        assign flash_wp_n = (USE_BOOT_SYSTEM != 0) ? boot_flash_wp_n : gpu_flash_wp_n;
        wire [16:0] selected_light_intensity;
        wire selected_fire_any = (effect_model == 5'd1) || (effect_model == 5'd2);
        wire selected_tifa = (effect_model == 5'd3);
        wire selected_lanstar = (effect_model == 5'd9);
        wire selected_unifei = (effect_model == 5'd10);
        wire selected_pior = (effect_model == 5'd11);
        wire selected_xadrez = (effect_model == 5'd12);
        wire selected_hello_kitty = (effect_model == 5'd13);
        wire selected_pato = (effect_model == 5'd14);
        wire selected_brumavela_vila = (effect_model == 5'd19);
        wire selected_brumavela_panorama = (effect_model == 5'd20);
        wire selected_brumavela_any = selected_brumavela_vila || selected_brumavela_panorama;
        // Ajustes por modelo validados na placa: panorama usa camera propria; alguns modelos
        // recebem luz mais alta/mais natural sem alterar o pipeline global.
        wire signed [31:0] camera_z_active;
        wire signed [31:0] animation_camera_z=(effect_model==5'd21)?32'sd314573:
              (effect_model==5'd22)?32'sd301466:(effect_model==5'd23)?32'sd419430:32'sd327680;
        // A camera dos modelos animados foi incorporada nas poses (mesma vista Python).
        // Zoom legado nao muda para os 21 IDs existentes; animados usam a distancia de referencia.
        wire signed [31:0] camera_z_effective = selected_brumavela_panorama ? 32'sh0000_0000 :
             ((effect_model == 5'd24 || (EXTENDED_CONTROLS == 0 && selected_animated)) ?
              animation_camera_z : camera_z_active);
        wire signed [31:0] light_x_effective;
        wire signed [31:0] light_y_effective;
        wire signed [31:0] light_z_effective;
        Model_Light_Direction u_model_light_direction
        (
            .model_id(effect_model),
            .default_x(light_x),.default_y(light_y),.default_z(light_z),
            .out_x(light_x_effective),.out_y(light_y_effective),.out_z(light_z_effective)
        );
        generate
            if (USE_BOOT_SYSTEM != 0)
            begin : Gen_BootSystem
                wire [3:0] boot_fault_code;
                wire [19:0] words_copied;
                wire [31:0] header_observed;
                assign boot_error_code = boot_fault_code;
                assign boot_words_copied = words_copied;
                assign boot_flash_header = header_observed;
                Asset_System #(.ENABLE_BENCHMARK(ENABLE_BENCHMARK),.MEM_CLOCK_MHZ(MEM_CLOCK_MHZ), .REGISTERED_PHY(EXTERNAL_PHY), .COMMON_FIFO_RESET(COMMON_FIFO_RESET),.ENABLE_ANIMATION(1),.FAST_STATIC(1)) u_boot_system
                (
                    .clk_gpu(clk),.clk_mem(clk_mem),
                    .rst_gpu_n(rst),.rst_mem_n(rst_mem),.fifo_reset_n(fifo_reset_n),
                    .selected_model(model_select_active),
                    .benchmark_mode(use_benchmark), .boot_mode_valid(boot_mode_valid),
                    .geometry_face_index(face_index),.geometry_render_start(gpu_start),
                    .geometry_face_valid(geometry_face_valid),
                    .geometry_face_word(geometry_face_word),
                    .animation_tick(animation_tick),.animation_frame_open(animation_frame_open),
                    .geometry_face_pose(geometry_face_pose),.geometry_face_pose_quad(geometry_face_pose_quad),
                    .geometry_stream_fault(geometry_stream_fault),
                    .flash_dq_in(EXTERNAL_PHY ? phy_rdata[15:0] : ssram_dq[15:0]),
                    .flash_word_addr(flash_word_addr),
                    .flash_ce_n(boot_flash_ce_n),.flash_oe_n(boot_flash_oe_n),
                    .flash_we_n(boot_flash_we_n),.flash_rst_n(boot_flash_rst_n),
                    .flash_wp_n(boot_flash_wp_n),
                    .b_req_valid(asset_b_req_valid),.b_req_ready(asset_b_req_ready),
                    .b_req_write(asset_b_req_write),
                    .b_req_addr(asset_b_req_addr),.b_req_wdata(asset_b_req_wdata),
                    .b_rsp_valid(asset_b_rsp_valid),.b_rsp_rdata(asset_b_rsp_rdata),
                    .d_req_valid(asset_d_req_valid),.d_req_ready(asset_d_req_ready),
                    .d_req_addr(asset_d_req_addr),.d_rsp_valid(asset_d_rsp_valid),
                    .d_rsp_rdata(asset_d_rsp_rdata),
                    .geom_wr_en(asset_geom_wr_en),.geom_wr_addr(asset_geom_wr_addr),
                    .geom_wr_data(asset_geom_wr_data),
                    .tex_wr_en(asset_tex_wr_en),.tex_wr_addr(asset_tex_wr_addr),
                    .tex_wr_data(asset_tex_wr_data),
                    .model_ready(model_ready),.model_busy(model_loading),
                    .boot_ready_gpu(boot_ready),.error(boot_error),
                    .error_code(boot_fault_code),.words_copied(words_copied),
                    .flash_header_observed(header_observed),
                    .fault_expected_data(fault_expected_data),
                    .fault_actual_data(fault_actual_data),
                    .fault_word_index(fault_word_index),
                    .fault_ssram_addr(fault_ssram_addr),
                    .catalog_face_count(catalog_face_count),
                    .boot_done_mem_diag(diag_boot_done_mem),
                    .boot_words_mem_diag(diag_boot_words_mem),
                    .diag448_flash(diag448_flash),
                    .diag448_write(diag448_write),
                    .diag448_read(diag448_read),
                    .diag448_seen(diag448_seen),
                    .diag_dma_page(diag_dma_page),
                    .diag_dma_gpu_data(diag_dma_gpu_data),
                    .diag_dma_mem_data(diag_dma_mem_data)
                );
            end
        endgenerate
        wire gpu_busy;
        wire gpu_done;
        wire gpu_draw_valid;
        wire gpu_frame_swapped;
        assign render_start_pulse = gpu_clear_frame;
        assign frame_swap_pulse = gpu_frame_swapped;
        wire rotate_y_active;
        wire signed [31:0] v1x, v1y, v1z;
        wire signed [31:0] v2x, v2y, v2z;
        wire signed [31:0] v3x, v3y, v3z;
        wire signed [31:0] u0, u1, u2;
        wire signed [31:0] v0, v1, v2;
        wire signed [31:0] normal_x, normal_y, normal_z;
        Scene_Controller #(
            .ENABLE_BENCHMARK(ENABLE_BENCHMARK),
            .FRAME_COUNT(FRAME_COUNT),
            .THETA_STEP(THETA_STEP),
            .AUTO_REPEAT(AUTO_REPEAT),
            .WAIT_FOR_SWAP(WAIT_FOR_SWAP),
            .LIVE_CONTROLS(LIVE_CONTROLS),
            .EXTENDED_CONTROLS(EXTENDED_CONTROLS),
            .TIME_ROTATION_ENABLE(TIME_ROTATION_ENABLE),
            .ANGLE_TICK_CYCLES(ANGLE_TICK_CYCLES),
            .CAMERA_Z_INIT_Q16(CAMERA_Z_Q16),
            .Z_STEP_Q16(Z_STEP_Q16),
            .Z_MIN_Q16(Z_MIN_Q16),
            .Z_MAX_Q16(Z_MAX_Q16),
            .ROTATE_Y_INIT(ROTATE_Y),
            .USE_CATALOG(USE_BOOT_SYSTEM),.PIPELINED_SUBMIT(1),.OVERLAP_CLEAR(1)
        ) u_scene_controller
            (
                .clk(clk),
                .rst(rst),
                .start_run(start_scene),
                .model_ready(model_ready),
                .geometry_ready(animation_geometry_ready && !geometry_stream_fault),
                .catalog_face_count(catalog_face_count),
                .zoom_out_pulse(zoom_out_pulse),
                .zoom_in_pulse(zoom_in_pulse),
                .toggle_axis_pulse(toggle_axis_pulse),
                .toggle_model_pulse(toggle_model_pulse),
                .reverse_models(reverse_models),
                .speed_mode(speed_mode),
                .benchmark_mode(use_benchmark),
                .model_select_active(model_select_active),
                .camera_z_live(camera_z_active),
                .rotate_y_live(rotate_y_active),
                .gpu_ready(gpu_ready),
                .gpu_done(gpu_done),
                .gpu_busy(gpu_busy),
                .frame_swapped(gpu_frame_swapped),
                .gpu_clear_frame(gpu_clear_frame),
                .gpu_start(gpu_start),
                .profile_scene_events(profile_events[10:8]),
                .face_index(face_index),
                .theta(theta),
                .frame_index(frame_index),
                .frame_done(frame_done),
                .rotation_done(rotation_done),
                .running(running)
            );

        generate
            if (USE_BOOT_SYSTEM != 0)
            begin : Gen_Streaming_Geometry
                Animation_Timer #(.TICK_CYCLES(ANIMATION_TICK_CYCLES)) u_anim_timer
                (.clk(clk),.rst_n(rst),.model_id(effect_model),.clear_frame(gpu_clear_frame),.frame_done(frame_done),
                 .frame_tick(animation_tick),.frame_open(animation_frame_open));
                Animation_Face_Adapter u_anim_adapter
                (.clk(clk),.rst_n(rst),.frame_open(animation_frame_open),.model_id(effect_model),.face_index(face_index),
                 .face_valid(geometry_face_valid),.face_word(geometry_face_word),.face_pose(geometry_face_pose),.face_pose_quad(geometry_face_pose_quad),
                 .ready(animation_geometry_ready),.transformed_word(geometry_decoded_word));
                Geometry_Word_Decoder u_geometry_decoder
                (
                    .face_word(geometry_decoded_word),
                    .face_index(face_index),.frame_index(frame_index),
                    .model_select(effect_model),
                    .v1x(v1x),.v1y(v1y),.v1z(v1z),
                    .v2x(v2x),.v2y(v2y),.v2z(v2z),
                    .v3x(v3x),.v3y(v3y),.v3z(v3z),
                    .u0(u0),.v0(v0),.u1(u1),.v1(v1),.u2(u2),.v2(v2),
                    .normal_x(normal_x),.normal_y(normal_y),.normal_z(normal_z),
                    .light_intensity(selected_light_intensity)
                );
            end
        endgenerate

        GPU #(
            .EXTERNAL_PHY(EXTERNAL_PHY),
            .COMMON_FIFO_RESET(COMMON_FIFO_RESET),
            .CAMERA_Z_Q16(CAMERA_Z_Q16),
            .ROTATE_Y(ROTATE_Y),
            .LIVE_TRANSFORM(LIVE_CONTROLS),
            .RASTER_LANES(RASTER_LANES)
        ) u_gpu
            (
                .clk(clk),
                .clk_vga(clk_vga),
                .clk_mem(clk_mem),
                .diag_mode(diag_mode),
                .diag_boot_done_mem(diag_boot_done_mem),
                .diag_boot_words_copied(diag_boot_words_mem),
                .diag_engine_counts(diag_engine_counts),
                .diag_arbit_counts(diag_arbit_counts),
                .rst_mem(rst_mem),.fifo_reset_n(fifo_reset_n),
                .frame_complete(frame_done),
                .frame_swapped(gpu_frame_swapped),
                .video_underflow(video_underflow),
                .mem_fault(mem_fault),
                .rst(rst),
                .rst_vga(rst_vga),
                .clear_frame(gpu_clear_frame),
                .start(gpu_start),
                .profile_gpu_events(profile_events[7:0]),
                .profile_group_launch(profile_group_launch),.profile_coverage(profile_coverage),
                .profile_mem_events(profile_mem_events),
                .theta(theta_effective),
                .model_select(effect_model),
                .light_override_valid(selected_fire_any || selected_tifa || effect_model==5'd24),
                .light_override_intensity(selected_light_intensity),
                .camera_z_live(camera_z_effective),
                .rotate_y_live(rotate_y_active),
                .v1x(v1x), .v1y(v1y), .v1z(v1z),
                .v2x(v2x), .v2y(v2y), .v2z(v2z),
                .v3x(v3x), .v3y(v3y), .v3z(v3z),
                .u0(u0), .u1(u1), .u2(u2),
                .v0(v0), .v1(v1), .v2(v2),
                .normal_x(normal_x),
                .normal_y(normal_y),
                .normal_z(normal_z),
                .light_x(light_x_effective),
                .light_y(light_y_effective),
                .light_z(light_z_effective),
                .ready(gpu_ready),
                .busy(gpu_busy),
                .done(gpu_done),
                .draw_valid(gpu_draw_valid),
                .vga_hsync(vga_hsync),
                .vga_vsync(vga_vsync),
                .vga_rgb332(vga_rgb332),
                .vga_pixel_x(vga_pixel_x), .vga_pixel_y(vga_pixel_y),
                .vga_pixel_active(vga_pixel_active),
                .ssram_clk(ssram_clk),
                .ssram_addr(ssram_addr),
                .ssram_dq(ssram_dq),
                .phy_rdata(phy_rdata), .phy_wdata(phy_wdata), .phy_drive(phy_drive),
                .ssram_ce_n(ssram_ce_n),
                .ssram_oe_n(ssram_oe_n),
                .ssram_we_n(ssram_we_n),
                .ssram_adsc_n(ssram_adsc_n),
                .ssram_adsp_n(ssram_adsp_n),
                .ssram_adv_n(ssram_adv_n),
                .ssram_gw_n(ssram_gw_n),
                .ssram_be_n(ssram_be_n),
                .flash_ce_n(gpu_flash_ce_n),
                .flash_oe_n(gpu_flash_oe_n),
                .flash_we_n(gpu_flash_we_n),
                .flash_rst_n(gpu_flash_rst_n),
                .flash_wp_n(gpu_flash_wp_n),
                .asset_b_req_valid(asset_b_req_valid),.asset_b_req_ready(asset_b_req_ready),
                .asset_b_req_write(asset_b_req_write),
                .asset_b_req_addr(asset_b_req_addr),.asset_b_req_wdata(asset_b_req_wdata),
                .asset_b_rsp_valid(asset_b_rsp_valid),.asset_b_rsp_rdata(asset_b_rsp_rdata),
                .asset_d_req_valid(asset_d_req_valid),.asset_d_req_ready(asset_d_req_ready),
                .asset_d_req_addr(asset_d_req_addr),.asset_d_rsp_valid(asset_d_rsp_valid),
                .asset_d_rsp_rdata(asset_d_rsp_rdata),
                .asset_tex_wr_en(asset_tex_wr_en),.asset_tex_wr_addr(asset_tex_wr_addr),
                .asset_tex_wr_data(asset_tex_wr_data),
                .z_fault(z_fault)
            );

endmodule
