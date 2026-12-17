`timescale 1ns/1ps
// V08.3.2: HUD branco/verde, FPS de swaps e duracao da renderizacao.
// GPU 60 MHz, SSRAM 110 MHz, VGA 40 MHz, Z9, double buffering.
// V581: SW0 direction; SW1 zoom/speed; KEY0..2 repeat; KEY3 short/long retained.
module DE2i150_GPU_Top #(parameter integer RASTER_LANES=16)
    (
        input CLOCK_50,
        input [3:0] KEY,
        input [6:0] SW,
        input SW17,
        input SW16,
        output [6:0] HEX0, HEX1, HEX2, HEX3,
        output [6:0] HEX4, HEX5, HEX6, HEX7,
        output [17:0] LEDR,
        output [8:0] LEDG,
        output [7:0] VGA_R, VGA_G, VGA_B,
        output VGA_CLK, VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N,
        output SSRAM_CLK,
        output [3:0] SSRAM_BE,
        output SSRAM0_CE_N,
        output SSRAM1_CE_N,
        output SSRAM_OE_N,
        output SSRAM_WE_N,
        output SSRAM_ADSC_N,
        output SSRAM_ADSP_N,
        output SSRAM_ADV_N,
        output SSRAM_GW_N,
        output [26:1] FS_ADDR,
        inout [31:0] FS_DQ,
        output FL_CE_N,
        output FL_OE_N,
        output FL_WE_N,
        output FL_RST_N,
        output FL_WP_N
    );

        wire [19:0] boot_words_mem_diag;
        wire clk_gpu50;
        wire clk_ssram60_180;
        wire clk_mem60;
        wire clk_mem_rx;
        wire rst_mem_n;
        wire clk_vga40;
        wire clk_dac40_180;
        wire clk_ssram_legado_sem_uso;
        wire video_underflow;
        wire mem_fault;
        wire pll_locked;
        wire rst_n;
        wire rst_vga_n;
        wire [1:0] diag_mode = 2'b00; // boot sempre exclusivo
        wire [31:0] diag_engine_counts;
        wire [31:0] diag_arbit_counts;
        wire [31:0] diag448_flash, diag448_write, diag448_read;
        wire [2:0] diag448_seen;
        wire [3:0] diag_dma_page = {SW[4],SW[2:0]};
        wire [31:0] diag_dma_gpu_data,diag_dma_mem_data;
        // V5.1: declarar ANTES de usar em LEDG / monitor de barramento.
        reg overlap_seen;
        reg [25:0] diag_heartbeat;
        reg boot_seen;
        wire zoom_out_pulse;
        wire zoom_in_pulse;
        wire toggle_axis_pulse;
        wire toggle_model_pulse;
        wire [4:0] model_select_active;
        wire start_sequence;
        GPU_Clock_Generator u_pll
            (
                .inclk0(CLOCK_50),
                .reset_n(1'b1),
                .c0(clk_gpu50),
                .c1(clk_ssram60_180),
                .c2(clk_vga40),
                .c3(clk_dac40_180),
                .c4(clk_mem60), .rx_clk(clk_mem_rx),
                .locked(pll_locked)
            );
        // KEY3: toque curto alterna o eixo; segurar >=1 s reinicia todos
        // os dominios. O detector depende so do PLL (nao do proprio reset).
        wire key3_long_reset;
        wire system_reset_n = pll_locked && !key3_long_reset;
        Button_ShortLong #(.LONG_PRESS_CYCLES(60000000)) u_key3_control
        (
            .clk(clk_gpu50),
            .rst_n(pll_locked),
            .button_n(KEY[3]),
            .short_pulse(toggle_axis_pulse),
            .long_reset_hold(key3_long_reset)
        );
        Reset_Synchronizer u_reset
            (
                .clk(clk_gpu50),
                .rst_n_async(system_reset_n),
                .rst_n(rst_n)
            );
        Reset_Synchronizer u_reset_vga
            (
                .clk(clk_vga40),
                .rst_n_async(system_reset_n),
                .rst_n(rst_vga_n)
            );
        Reset_Synchronizer u_reset_mem
        (
            .clk(clk_mem60),
            .rst_n_async(system_reset_n),
            .rst_n(rst_mem_n)
        );
        wire benchmark_mode, boot_mode_valid;
        Boot_Mode_Select u_boot_mode
        (
            .clk(clk_gpu50), .rst_n(rst_n), .sw16_async(SW16),
            .benchmark_mode(benchmark_mode), .mode_valid(boot_mode_valid)
        );
        wire [1:0] control_switches;
        Control_Switch_Sync #(.STABLE_CYCLES(600000)) u_control_switches
            (.clk(clk_gpu50), .rst(rst_n), .switches(SW[1:0]), .stable(control_switches));
        Button_Pulse #(.REPEAT_ENABLE(1),.FIRST_CYCLES(21000000),.REPEAT_CYCLES(7200000)) u_key0
            (
                .clk(clk_gpu50), .rst(rst_n),
                .button_n(KEY[0]), .pulse(zoom_out_pulse)
            );
        Button_Pulse #(.REPEAT_ENABLE(1),.FIRST_CYCLES(21000000),.REPEAT_CYCLES(7200000)) u_key1
            (
                .clk(clk_gpu50), .rst(rst_n),
                .button_n(KEY[1]), .pulse(zoom_in_pulse)
            );
        Button_Pulse #(.REPEAT_ENABLE(1), .FIRST_CYCLES(30000000), .REPEAT_CYCLES(24000000)) u_key2
            (
                .clk(clk_gpu50), .rst(rst_n),
                .button_n(KEY[2]), .pulse(toggle_model_pulse)
            );
        always @(posedge clk_gpu50 or negedge rst_n)
            begin
                if (!rst_n)
                    begin
                        boot_seen <= 1'b0;
                    end
                else
                    begin
                        boot_seen <= 1'b1;
                    end
            end
        assign start_sequence = rst_n && !boot_seen;


        wire [21:0] flash_word_addr;
        wire boot_ready,boot_error,model_loading;
        wire [3:0] boot_error_code;
        wire [19:0] boot_words_copied;
        wire [31:0] boot_flash_header;
        wire [31:0] fault_expected_data;
        wire [31:0] fault_actual_data;
        wire [19:0] fault_word_index;
        wire [19:0] fault_ssram_addr;
        wire [18:0] memory_addr;
        wire [1:0] memory_ce_n;
        wire [3:0] memory_be_n;
        wire [31:0] phy_rdata,phy_wdata;
        wire phy_drive;
        wire [31:0] legacy_dq_unused;
        wire mem_oe_n,mem_we_n,mem_adsc_n,mem_adsp_n,mem_adv_n,mem_gw_n;
        wire fl_ce_raw,fl_oe_raw,fl_we_raw,fl_rst_raw,fl_wp_raw;
        wire phy_overlap;

        wire scene_start_level;
        Scene_Start_Stretch u_start_stretch
            (
                .clk(clk_gpu50), .rst(rst_n),
                .start_pulse(start_sequence),
                .start_level(scene_start_level)
            );
        wire [7:0] rgb332;
        wire [7:0] rgb332_hud;
        wire [10:0] vga_pixel_x;
        wire [9:0] vga_pixel_y;
        wire vga_pixel_active;
        wire render_start_pulse;
        wire frame_swap_pulse;
        wire [169:0] performance_mailbox, performance_vga_data;
        wire performance_valid, performance_ready, performance_vga_valid;
        wire [10:0] profile_events;
        wire profile_group_launch;
        wire [RASTER_LANES-1:0] profile_coverage;
        wire [2:0] profile_mem_events;
        wire vga_hsync_internal, vga_vsync_internal;
        wire vga_hsync_hud, vga_vsync_hud;
        wire frame_done, rotation_done, running, z_fault;
        wire [7:0] frame_index;
        wire [9:0] theta;
        wire [13:0] face_index;
        Scene_Render_System #(
            .EXTERNAL_PHY(1), .MEM_CLOCK_MHZ(110), .COMMON_FIFO_RESET(1),
            .ENABLE_BENCHMARK(1),
            .FRAME_COUNT(128),
            .THETA_STEP(10'd8),
            .AUTO_REPEAT(1),
            .WAIT_FOR_SWAP(1),
            .CAMERA_Z_Q16(32'sh0008_0000),
            .ROTATE_Y(1),
            .LIVE_CONTROLS(1),
            .EXTENDED_CONTROLS(1),
            .RASTER_LANES(RASTER_LANES),
            .TIME_ROTATION_ENABLE(1),
            .ANGLE_TICK_CYCLES(234375), // ~4 s/volta @ 60 MHz
            .ANIMATION_TICK_CYCLES(3000000),
            .Z_STEP_Q16(32'sh0000_8000),
            .Z_MIN_Q16(32'sh8000_0000),
            .Z_MAX_Q16(32'sh7FFF_FFFF)
        ) u_demo
            (
                .clk(clk_gpu50), .clk_vga(clk_vga40),
                .clk_mem(clk_mem60), .rst_mem(rst_mem_n), .fifo_reset_n(system_reset_n),
                .diag_mode(diag_mode),
                .diag_engine_counts(diag_engine_counts),
                .diag_arbit_counts(diag_arbit_counts),
                .diag448_flash(diag448_flash),
                .diag448_write(diag448_write),
                .diag448_read(diag448_read),
                .diag448_seen(diag448_seen),
                .diag_dma_page(diag_dma_page),
                .diag_dma_gpu_data(diag_dma_gpu_data),
                .diag_dma_mem_data(diag_dma_mem_data),
                .rst(rst_n), .rst_vga(rst_vga_n),
                .start_run(scene_start_level),
                .benchmark_mode(benchmark_mode), .boot_mode_valid(boot_mode_valid),
                .zoom_out_pulse(zoom_out_pulse),
                .zoom_in_pulse(zoom_in_pulse),
                .toggle_axis_pulse(toggle_axis_pulse),
                .toggle_model_pulse(toggle_model_pulse),
                .reverse_models(control_switches[0]),
                .speed_mode(control_switches[1]),
                .model_select_active(model_select_active),
                .flash_word_addr(flash_word_addr),
                .boot_ready(boot_ready),.boot_error(boot_error),
                .model_loading(model_loading),
                .boot_error_code(boot_error_code),
                .boot_words_copied(boot_words_copied),
                .boot_words_mem_diag(boot_words_mem_diag),
                .boot_flash_header(boot_flash_header),
                .fault_expected_data(fault_expected_data),
                .fault_actual_data(fault_actual_data),
                .fault_word_index(fault_word_index),
                .fault_ssram_addr(fault_ssram_addr),
                .light_x(32'sh0000_6883),
                .light_y(-32'sh0000_6883),
                .light_z(-32'sh0000_D106),
                .vga_rgb332(rgb332),
                .vga_pixel_x(vga_pixel_x),
                .vga_pixel_y(vga_pixel_y),
                .vga_pixel_active(vga_pixel_active),
                .render_start_pulse(render_start_pulse),
                .profile_events(profile_events),.profile_group_launch(profile_group_launch),
                .profile_coverage(profile_coverage),.profile_mem_events(profile_mem_events),
                .frame_swap_pulse(frame_swap_pulse),
                .vga_hsync(vga_hsync_internal),
                .vga_vsync(vga_vsync_internal),
                .frame_done(frame_done),
                .rotation_done(rotation_done), .running(running),
                .frame_index(frame_index), .theta(theta), .face_index(face_index),

                .ssram_clk(clk_ssram_legado_sem_uso),
                .ssram_addr(memory_addr),
                .ssram_dq(legacy_dq_unused),
                .phy_rdata(phy_rdata), .phy_wdata(phy_wdata), .phy_drive(phy_drive),
                .ssram_ce_n(memory_ce_n),
                .ssram_oe_n(mem_oe_n),
                .ssram_we_n(mem_we_n),
                .ssram_adsc_n(mem_adsc_n),
                .ssram_adsp_n(mem_adsp_n),
                .ssram_adv_n(mem_adv_n),
                .ssram_gw_n(mem_gw_n),
                .ssram_be_n(memory_be_n),
                .flash_ce_n(fl_ce_raw),
                .flash_oe_n(fl_oe_raw),
                .flash_we_n(fl_we_raw),
                .flash_rst_n(fl_rst_raw),
                .flash_wp_n(fl_wp_raw),
                .z_fault(z_fault),
                .video_underflow(video_underflow),
                .mem_fault(mem_fault)
            );

        // V5.4.0: todos os sinais de memoria atraves de registradores apos MUX.
        // Nomes clk_mem60 e clk_ssram60_180 mantidos para hierarquia legada;
        // nesta revisao c4=110MHz, c1=110MHz fase 8,409ns, c0 RX fase 7,5ns.
        assign SSRAM_CLK = clk_ssram60_180;
        Shared_Memory_PHY #(.INDEPENDENT_RX(1)) u_memory_phy
        (
            .clk(clk_mem60), .rst_n(rst_mem_n), .rx_clk(clk_mem_rx),
            .s_addr(memory_addr), .s_ce_n(memory_ce_n), .s_be_n(memory_be_n),
            .s_oe_n(mem_oe_n), .s_we_n(mem_we_n), .s_adsc_n(mem_adsc_n),
            .s_adsp_n(mem_adsp_n), .s_adv_n(mem_adv_n), .s_gw_n(mem_gw_n),
            .s_wdata(phy_wdata), .s_drive(phy_drive), .rdata(phy_rdata),
            .f_addr(flash_word_addr), .f_ce_n(fl_ce_raw), .f_oe_n(fl_oe_raw),
            .f_rst_n(fl_rst_raw), .overlap(phy_overlap),
            .FS_ADDR(FS_ADDR), .FS_DQ(FS_DQ), .SSRAM_BE(SSRAM_BE),
            .SSRAM0_CE_N(SSRAM0_CE_N), .SSRAM1_CE_N(SSRAM1_CE_N),
            .SSRAM_OE_N(SSRAM_OE_N), .SSRAM_WE_N(SSRAM_WE_N),
            .SSRAM_ADSC_N(SSRAM_ADSC_N), .SSRAM_ADSP_N(SSRAM_ADSP_N),
            .SSRAM_ADV_N(SSRAM_ADV_N), .SSRAM_GW_N(SSRAM_GW_N),
            .FL_CE_N(FL_CE_N), .FL_OE_N(FL_OE_N), .FL_WE_N(FL_WE_N),
            .FL_RST_N(FL_RST_N), .FL_WP_N(FL_WP_N)
        );

        GPU_Performance_Counter #(
            .CLOCK_HZ(60000000),.LANES(RASTER_LANES)
        ) u_performance_counter
        (
            .clk(clk_gpu50), .rst_n(rst_n),
            .render_start(render_start_pulse),
            .render_done(frame_done),
            .frame_swapped(frame_swap_pulse),
            .profile_events(profile_events),.profile_group_launch(profile_group_launch),
            .profile_coverage(profile_coverage),.clk_mem(clk_mem60),.rst_mem(rst_mem_n),
            .profile_mem_events(profile_mem_events),
            .mailbox_data(performance_mailbox),
            .mailbox_valid(performance_valid),.mailbox_ready(performance_ready),
            .fifo_reset_n(system_reset_n)
        );

        Async_FIFO #(.WIDTH(170),.AW(3)) u_performance_fifo
        (
            .wr_clk(clk_gpu50),.rd_clk(clk_vga40),.rst_n(system_reset_n),
            .wr_valid(performance_valid),.wr_ready(performance_ready),.wr_data(performance_mailbox),
            .rd_valid(performance_vga_valid),.rd_ready(rst_vga_n),.rd_data(performance_vga_data)
        );

        VGA_HUD u_vga_hud
        (
            .clk(clk_vga40), .rst_n(rst_vga_n),
            .pixel_x(vga_pixel_x), .pixel_y(vga_pixel_y),
            .pixel_active(vga_pixel_active), .rgb_in(rgb332),
            .hsync_in(vga_hsync_internal), .vsync_in(vga_vsync_internal),
            .mailbox_data(performance_vga_data),
            .mailbox_valid(performance_vga_valid),.profile_enable_async(SW17),
            .rgb_out(rgb332_hud),
            .hsync_out(vga_hsync_hud), .vsync_out(vga_vsync_hud)
        );

        VGA_RGB332_Adapter u_vga_adapter
            (
                .rgb332(rgb332_hud), .hsync(vga_hsync_hud),
                .vsync(vga_vsync_hud), .pixel_clk(clk_dac40_180),
                .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
                .VGA_CLK(VGA_CLK), .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
                .VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N)
            );
        // LEDG[8] falha de boot; [7] modelo carregando; [6] boot concluido.
        assign LEDG = {boot_error,boot_ready,overlap_seen,
                       1'b0, 1'b0,
                       model_loading,pll_locked,diag_heartbeat[25],SW[3]};
        // LEDs 18 bits: 3(modelo) + 10(face) + 1(theta) + 4(frame).
        // DEBUG V08.5.8.2: em falha, LEDR[17:14] = fault_code,
        // LEDR[13:0] = palavras verificadas & 0x3FFF (modulo 16384).
        // Em operacao normal, LEDR preserva a funcionalidade antiga.
        // Diagnostico V08.5.8.4: comparacao real na falha do readback.
        // LEDR[17:0] mostra somente os 18 LEDs VERMELHOS.
        // Sem tecla: erro[3:0] + progresso[13:0], compativel V08.5.8.3.
        // KEY0: dado esperado LOW[15:0] (lido pela Flash).
        // KEY1: dado esperado HIGH[31:16].
        // KEY2: dado recebido LOW[15:0] (readback SSRAM).
        // KEY3 curto alterna eixo; longo reinicia (diagnostico em SW/HEX).
        // KEY0+KEY1: indice completo da primeira falha (18 LSB).
        // KEY2+KEY3 pode trocar modelo e eixo simultaneamente.
        // Os dados ficam CONGELADOS no ciclo em que fault_code vira 6.
        // Outros codigos de erro nao recebem esses snapshots.
        assign LEDR = boot_error ?
                        ((!KEY[0] && !KEY[1]) ? fault_word_index[17:0] :
                         (!KEY[2] && !KEY[3]) ? fault_ssram_addr[17:0] :
                         !KEY[0] ? {2'b00,fault_expected_data[15:0]} :
                         !KEY[1] ? {2'b00,fault_expected_data[31:16]} :
                         !KEY[2] ? {2'b00,fault_actual_data[15:0]} :
                         !KEY[3] ? {2'b00,fault_actual_data[31:16]} :
                         {boot_error_code,boot_words_copied[13:0]}) :
                        {model_select_active, face_index[7:0], theta[0], frame_index[3:0]};

        // V5: instrumentacao do barramento fisico compartilhado e trafego.
        wire flash_selected = !fl_ce_raw;
        wire ssram_selected = (memory_ce_n != 2'b11);
        wire bus_overlap = (flash_selected && ssram_selected) || phy_overlap;
        // Monitor de seguranca: apenas overlap sticky, sem contadores/snapshots.
        always @(posedge clk_mem60 or negedge rst_mem_n)
            begin
                if (!rst_mem_n) overlap_seen <= 1'b0;
                else if (bus_overlap) overlap_seen <= 1'b1;
            end
        always @(posedge clk_gpu50 or negedge rst_n)
            begin
                if (!rst_n) diag_heartbeat <= 0;
                else diag_heartbeat <= diag_heartbeat + 1'b1;
            end
        reg [31:0] diag_shown;
        always @(*)
        begin
            case ({SW[4],SW[2:0]})
                4'h0: diag_shown = boot_error ?
                      (32'hFA170000 | {28'd0,boot_error_code}) :
                      boot_ready ? 32'h600D600D :
                      (32'hB0070000 | {16'd0,boot_words_copied[15:0]});
                4'h1: diag_shown = 32'hD5000000 | {30'd0,diag_mode};
                4'h2: diag_shown = boot_error ? {13'd0,fault_word_index} :
                                              {12'd0,boot_words_copied};
                4'h3: diag_shown = fault_expected_data;
                4'h4: diag_shown = fault_actual_data;
                4'h5: diag_shown = {12'd0,fault_ssram_addr};
                default: diag_shown = 32'd0;
            endcase
        end
        wire [31:0] diag_display = diag_shown;
        Hex7Seg h0(.nibble(diag_display[3:0]),  .seg(HEX0));
        Hex7Seg h1(.nibble(diag_display[7:4]),  .seg(HEX1));
        Hex7Seg h2(.nibble(diag_display[11:8]), .seg(HEX2));
        Hex7Seg h3(.nibble(diag_display[15:12]),.seg(HEX3));
        Hex7Seg h4(.nibble(diag_display[19:16]),.seg(HEX4));
        Hex7Seg h5(.nibble(diag_display[23:20]),.seg(HEX5));
        Hex7Seg h6(.nibble(diag_display[27:24]),.seg(HEX6));
        Hex7Seg h7(.nibble(diag_display[31:28]),.seg(HEX7));
        // LEDG7=boot, LEDG8=fault. LEDG6=simultaneidade, LEDG1=heartbeat.
        // LEDR preserva diagnostico original em boot_error; SW3 lido em LEDG0.
endmodule
