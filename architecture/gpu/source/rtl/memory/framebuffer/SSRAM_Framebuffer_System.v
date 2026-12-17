`timescale 1ns/1ps
// V08 sistema completo de video: RGB332 double buffering U35/U46.
// GPU=30, VGA=40, barramento SSRAM=100 MHz. Z9 nao usa esta interface.
module SSRAM_Framebuffer_System
#(parameter integer USE_BOOT_SYSTEM=0, parameter integer EXTERNAL_PHY=0, parameter integer COMMON_FIFO_RESET=0, parameter integer ENABLE_BURST=EXTERNAL_PHY, parameter integer PIXEL_LANES=4, parameter integer NATIVE_BURST=(ENABLE_BURST && EXTERNAL_PHY && PIXEL_LANES==16), parameter integer CMD_WIDTH=(PIXEL_LANES==16?164:(PIXEL_LANES==8?93:56)))
(
    input clk_gpu, input clk_mem, input clk_vga,
    input [1:0] diag_mode,
    input diag_boot_done_mem,
    input [19:0] diag_boot_words_copied,
    output [31:0] diag_engine_counts,
    output [31:0] diag_arbit_counts,
    output [2:0] profile_mem_events,
    input rst_gpu, input rst_mem, input rst_vga, input fifo_reset_n,
    input fb_clear_start, output fb_clear_busy, output fb_clear_done,
    output fb_ready,
    input fb_wr_en, input [16:0] fb_wr_addr,
    input [8*PIXEL_LANES-1:0] fb_wr_data,input [PIXEL_LANES-1:0] fb_wr_mask,
    input frame_complete,output frame_swapped,
    output vga_hsync,output vga_vsync,output [7:0] vga_rgb332,
    output [10:0] vga_pixel_x, output [9:0] vga_pixel_y,
    output vga_pixel_active,
    output video_underflow,output mem_fault,
    output ssram_clk,output [18:0] ssram_addr,inout [31:0] ssram_dq,
    input [31:0] phy_rdata, output [31:0] phy_wdata, output phy_drive,
    output [1:0] ssram_ce_n,output ssram_oe_n,output ssram_we_n,
    output ssram_adsc_n,output ssram_adsp_n,output ssram_adv_n,
    output ssram_gw_n,output [3:0] ssram_be_n,
    output flash_ce_n,output flash_oe_n,output flash_we_n,
    output flash_rst_n,output flash_wp_n,
    input asset_b_req_valid,output asset_b_req_ready,input asset_b_req_write,
    input [19:0] asset_b_req_addr,input [31:0] asset_b_req_wdata,
    output asset_b_rsp_valid,output [31:0] asset_b_rsp_rdata,
    input asset_d_req_valid,output asset_d_req_ready,
    input [19:0] asset_d_req_addr,output asset_d_rsp_valid,
    output [31:0] asset_d_rsp_rdata
);
    wire cmd_wr_valid,cmd_wr_ready,cmd_rd_valid,cmd_rd_ready;
    wire [CMD_WIDTH-1:0] cmd_wr_data,pair_rd_data;
    wire [55:0] cmd_rd_data;
    wire cmd_native,mem_req_native,physical_req_native;
    wire [107:0] cmd_extra,mem_req_extra,physical_req_extra;
    wire pair_rd_valid,pair_rd_ready;
    wire pixel_wr_valid,pixel_wr_ready,pixel_rd_valid,pixel_rd_ready;
    wire [31:0] pixel_wr_data,pixel_rd_data;
    wire front_valid;
    wire video_flush_request, video_flush_ack;
    wire fifo_reset = COMMON_FIFO_RESET ? fifo_reset_n : rst_gpu;
    wire video_wr_ready, video_rd_marker;
    reg marker_sent;
    wire send_marker = video_flush_ack && !marker_sent;
    // Marker segue todos os pixels antigos no MESMO fluxo FIFO.
    assign pixel_wr_ready = video_wr_ready && !send_marker;
    always @(posedge clk_mem or negedge rst_mem)
        begin
            if (!rst_mem) marker_sent <= 1'b0;
            else if (!video_flush_ack) marker_sent <= 1'b0;
            else if (send_marker && video_wr_ready) marker_sent <= 1'b1;
        end
    wire vblank_start;
    wire ack_toggle;
    wire back_bank_unused;
    wire mem_req_valid,mem_req_ready,mem_req_write,mem_req_burst,mem_rsp_valid;
    wire [19:0] mem_req_addr;
    wire [31:0] mem_req_wdata,mem_rsp_rdata;
    wire [3:0] mem_req_byte_en;
    // V5.1: engine_req_ready precisa estar declarado antes do monitor.
    wire engine_req_ready,engine_req_ready_arb,engine_rsp_valid;
    wire [31:0] engine_rsp_rdata;
    wire diag_engine_valid_arb, diag_engine_blocked;
    Boot_Engine_Gate u_diag_engine_gate
    (
        .mode(diag_mode), .boot_done_mem(diag_boot_done_mem),
        .words_copied(diag_boot_words_copied),
        .engine_valid(mem_req_valid),
        .engine_valid_to_arb(diag_engine_valid_arb),
        .engine_blocked(diag_engine_blocked)
    );
    assign diag_engine_counts = 32'd0;
    assign diag_arbit_counts = 32'd0;

    Framebuffer_Write_Port #(.BURST_CLEAR(ENABLE_BURST && EXTERNAL_PHY),.PIXEL_LANES(PIXEL_LANES),.CMD_WIDTH(CMD_WIDTH)) u_gpu_fb_port
    (
        .clk(clk_gpu),.rst(rst_gpu),
        .clear_start(fb_clear_start),.clear_busy(fb_clear_busy),
        .clear_done(fb_clear_done),.ready(fb_ready),
        .wr_en(fb_wr_en),.wr_addr(fb_wr_addr),
        .wr_data(fb_wr_data),.wr_mask(fb_wr_mask),
        .frame_complete(frame_complete),
        .swap_ack_toggle_async(ack_toggle),.swap_ack_pulse(frame_swapped),
        .fifo_wr_valid(cmd_wr_valid),.fifo_wr_ready(cmd_wr_ready),
        .fifo_wr_data(cmd_wr_data),.back_bank(back_bank_unused)
    );
    // O reset da FIFO de comandos vem do dominio produtor GPU30;
    // a propria DCFIFO sincroniza a liberacao em GPU30 e MEM100.
    // NUNCA combinar resets locais de clocks diferentes por AND.
    // Preserve capacity in pixel groups: 1024*8 = 512*16 = 8192 pixels.
    // Do not widen a 1024-entry FIFO unnecessarily on the 720-M9K device.
    Async_FIFO #(.WIDTH(CMD_WIDTH),.AW(PIXEL_LANES==16 ? 9 : 10)) u_gpu_cmd_fifo
    (
        .wr_clk(clk_gpu),.rd_clk(clk_mem),.rst_n(fifo_reset),
        .wr_valid(cmd_wr_valid),.wr_ready(cmd_wr_ready),.wr_data(cmd_wr_data),
        .rd_valid(pair_rd_valid),.rd_ready(pair_rd_ready),.rd_data(pair_rd_data)
    );
    // The 16-lane serializer has a two-entry registered-credit input buffer.
    // No active word is allowed to cross a subsequent FENCE.
    Framebuffer_Command_Serializer #(.PIXEL_LANES(PIXEL_LANES),.CMD_WIDTH(CMD_WIDTH),.NATIVE_BURST(NATIVE_BURST)) u_serializer
    (
        .clk(clk_mem),.rst(rst_mem),.in_valid(pair_rd_valid),.in_ready(pair_rd_ready),.in_data(pair_rd_data),
        .out_valid(cmd_rd_valid),.out_ready(cmd_rd_ready),.out_data(cmd_rd_data),.out_native(cmd_native),.out_extra(cmd_extra)
    );
    wire physical_req_valid,physical_req_ready,physical_req_write,physical_req_burst,physical_rsp_valid;
    wire profile_mem_wait = (mem_req_valid && !engine_req_ready) ||
        (asset_d_req_valid && !asset_d_req_ready) || (asset_b_req_valid && !asset_b_req_ready);
    assign profile_mem_events = {physical_req_ready && profile_mem_wait,
        profile_mem_wait, !physical_req_ready};
    wire [19:0] physical_req_addr;
    wire [31:0] physical_req_wdata,physical_rsp_rdata;
    wire [3:0] physical_req_byte_en;
    generate
        if(USE_BOOT_SYSTEM != 0)
        begin : Gen_Asset_Arbiter
            SSRAM_Access_Arbiter u_asset_arbiter
            (
                .clk(clk_mem),.rst_n(rst_mem),
                .e_req_valid(diag_engine_valid_arb),.e_req_ready(engine_req_ready_arb),
                .e_req_write(mem_req_write),.e_req_burst(mem_req_burst),.e_req_addr(mem_req_addr),
                .e_req_native(mem_req_native),.e_req_extra(mem_req_extra),
                .e_req_wdata(mem_req_wdata),.e_req_byte_en(mem_req_byte_en),
                .e_rsp_valid(engine_rsp_valid),.e_rsp_rdata(engine_rsp_rdata),
                .b_req_valid(asset_b_req_valid),.b_req_ready(asset_b_req_ready),
                .b_req_write(asset_b_req_write),
                .b_req_addr(asset_b_req_addr),.b_req_wdata(asset_b_req_wdata),
                .b_rsp_valid(asset_b_rsp_valid),.b_rsp_rdata(asset_b_rsp_rdata),
                .d_req_valid(asset_d_req_valid),.d_req_ready(asset_d_req_ready),
                .d_req_addr(asset_d_req_addr),.d_rsp_valid(asset_d_rsp_valid),
                .d_rsp_rdata(asset_d_rsp_rdata),
                .mem_req_valid(physical_req_valid),.mem_req_ready(physical_req_ready),
                .mem_req_write(physical_req_write),.mem_req_burst(physical_req_burst),.mem_req_addr(physical_req_addr),
                .mem_req_native(physical_req_native),.mem_req_extra(physical_req_extra),
                .mem_req_wdata(physical_req_wdata),.mem_req_byte_en(physical_req_byte_en),
                .mem_rsp_valid(physical_rsp_valid),.mem_rsp_rdata(physical_rsp_rdata)
            );
            // V5.2.1: FENCE eh um comando LOCAL, sem req_valid fisico.
            // Arbiter gera ready somente para requisicoes SSRAM reais;
            // conceder credito de ociosidade apenas ao FENCE, apos boot.
            SSRAM_Fence_Ready_Gate u_fence_ready
            (
                .boot_done_mem(diag_boot_done_mem),
                .engine_req_valid_raw(mem_req_valid),
                .boot_req_valid(asset_b_req_valid),
                .dma_req_valid(asset_d_req_valid),
                .physical_req_ready(physical_req_ready),
                .arbiter_engine_ready(engine_req_ready_arb),
                .engine_req_ready(engine_req_ready)
            );
        end
        else
        begin : Gen_Legacy_No_Assets
            assign physical_req_native=mem_req_native;
            assign physical_req_extra=mem_req_extra;
            assign physical_req_valid = mem_req_valid;
            assign physical_req_write = mem_req_write;
            assign physical_req_burst = mem_req_burst;
            assign physical_req_addr = mem_req_addr;
            assign physical_req_wdata = mem_req_wdata;
            assign physical_req_byte_en = mem_req_byte_en;
            assign engine_req_ready = physical_req_ready;
            assign engine_rsp_valid = physical_rsp_valid;
            assign engine_rsp_rdata = physical_rsp_rdata;
            assign asset_b_req_ready = 1'b0;
            assign asset_b_rsp_valid = 1'b0;
            assign asset_b_rsp_rdata = 32'd0;
            assign asset_d_req_ready = 1'b0;
            assign asset_d_rsp_valid = 1'b0;
            assign asset_d_rsp_rdata = 32'd0;
        end
    endgenerate
    SSRAM_Framebuffer_Engine #(.NATIVE_BURST(NATIVE_BURST)) u_engine
    (
        .clk(clk_mem),.rst(rst_mem),
        .cmd_native(cmd_native),.cmd_extra(cmd_extra),.cmd_data(cmd_rd_data),.cmd_valid(cmd_rd_valid),.cmd_ready(cmd_rd_ready),
        .pixel_data(pixel_wr_data),.pixel_valid(pixel_wr_valid),
        .pixel_ready(pixel_wr_ready),
        .video_flush_async(video_flush_request),.video_flush_ack(video_flush_ack),
        .swap_ack_toggle(ack_toggle),.front_valid(front_valid),
        .mem_req_valid(mem_req_valid),.mem_req_ready(engine_req_ready),
        .mem_req_write(mem_req_write),.mem_req_burst(mem_req_burst),.mem_req_addr(mem_req_addr),
        .mem_req_native(mem_req_native),.mem_req_extra(mem_req_extra),
        .mem_req_wdata(mem_req_wdata),.mem_req_byte_en(mem_req_byte_en),
        .mem_rsp_valid(engine_rsp_valid),.mem_rsp_rdata(engine_rsp_rdata),
        .protocol_fault(mem_fault)
    );
    // FIFO nunca recebe reset periodico. Bit 32 = marcador de flush.
    Async_FIFO #(.WIDTH(33),.AW(10)) u_video_fifo
    (
        .wr_clk(clk_mem),.rd_clk(clk_vga),.rst_n(fifo_reset),
        .wr_valid(send_marker || pixel_wr_valid),.wr_ready(video_wr_ready),
        .wr_data({send_marker, send_marker ? 32'd0 : pixel_wr_data}),
        .rd_valid(pixel_rd_valid),.rd_ready(pixel_rd_ready),
        .rd_data({video_rd_marker,pixel_rd_data})
    );
    VGA_FIFO_Controller u_vga
    (
        .clk(clk_vga),.rst(rst_vga),
        .fifo_data(pixel_rd_data),.fifo_valid(pixel_rd_valid),
        .fifo_ready(pixel_rd_ready),
        .front_valid_async(front_valid),
        .vblank_start(vblank_start),.flush_request(video_flush_request),.fifo_marker(video_rd_marker),
        .underflow(video_underflow),
        .hsync(vga_hsync),.vsync(vga_vsync),.rgb332(vga_rgb332),
        .pixel_x(vga_pixel_x),.pixel_y(vga_pixel_y),.pixel_active(vga_pixel_active)
    );
    SSRAM_Controller #(.EXTERNAL_PHY(EXTERNAL_PHY),.ENABLE_BURST(ENABLE_BURST),.NATIVE_BURST(NATIVE_BURST)) u_ssram_controller
    (
        .clk(clk_mem),.rst(rst_mem),
        .req_native(physical_req_native),.req_extra(physical_req_extra),
        .req_valid(physical_req_valid),.req_ready(physical_req_ready),
        .req_write(physical_req_write),.req_burst(physical_req_burst),.req_addr(physical_req_addr),
        .req_wdata(physical_req_wdata),.req_byte_en(physical_req_byte_en),
        .rsp_valid(physical_rsp_valid),.rsp_rdata(physical_rsp_rdata),
        .ssram_clk(ssram_clk),.ssram_addr(ssram_addr),.ssram_dq(ssram_dq),
                .phy_rdata(phy_rdata), .phy_wdata(phy_wdata), .phy_drive(phy_drive),
        .ssram_ce_n(ssram_ce_n),.ssram_oe_n(ssram_oe_n),
        .ssram_we_n(ssram_we_n),.ssram_adsc_n(ssram_adsc_n),
        .ssram_adsp_n(ssram_adsp_n),.ssram_adv_n(ssram_adv_n),
        .ssram_gw_n(ssram_gw_n),.ssram_be_n(ssram_be_n),
        .flash_ce_n(flash_ce_n),.flash_oe_n(flash_oe_n),
        .flash_we_n(flash_we_n),.flash_rst_n(flash_rst_n),.flash_wp_n(flash_wp_n)
    );
endmodule
