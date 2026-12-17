`timescale 1ns/1ps
// Coordenacao completa de boot Flash -> SSRAM -> caches GPU30.
// V541: boot e modelos em GPU30; Flash/SSRAM em MEM100 no modo REGISTERED_PHY.
// Requests/responses completos por Async_FIFO; done para MEM por 2 FF.
// O modo legado direto permanece para regressoes antigas.
module Asset_System
#(parameter integer MEM_CLOCK_MHZ=60, parameter integer REGISTERED_PHY=0, parameter integer COMMON_FIFO_RESET=0, parameter integer ENABLE_ANIMATION=0, parameter integer FAST_STATIC=0, parameter integer ENABLE_BENCHMARK=0)
(
    input clk_gpu, input clk_mem,
    input benchmark_mode, input boot_mode_valid,
    input rst_gpu_n, input rst_mem_n, input fifo_reset_n,
    input [4:0] selected_model,
    input [13:0] geometry_face_index,
    input geometry_render_start,
    output geometry_face_valid,
    output [223:0] geometry_face_word,
    output geometry_stream_fault,
    input [16:0] animation_tick, input animation_frame_open,
    output [127:0] geometry_face_pose, output geometry_face_pose_quad,
    input [15:0] flash_dq_in,
    output [21:0] flash_word_addr,
    output flash_ce_n,output flash_oe_n,output flash_we_n,
    output flash_rst_n,output flash_wp_n,
    output b_req_valid,input b_req_ready,output b_req_write,
    output [19:0] b_req_addr,output [31:0] b_req_wdata,
    input b_rsp_valid,input [31:0] b_rsp_rdata,
    output d_req_valid,input d_req_ready,output [19:0] d_req_addr,
    input d_rsp_valid,input [31:0] d_rsp_rdata,
    output geom_wr_en,output [13:0] geom_wr_addr,output [223:0] geom_wr_data,
    output tex_wr_en,output [11:0] tex_wr_addr,output [31:0] tex_wr_data,
    output model_ready,output model_busy,output boot_ready_gpu,
    output error,output [3:0] error_code,
    output [19:0] words_copied,
    output [31:0] flash_header_observed,
    output [31:0] fault_expected_data,
    output [31:0] fault_actual_data,
    output [19:0] fault_word_index,
    output [19:0] fault_ssram_addr,
    output [13:0] catalog_face_count,
    output boot_done_mem_diag,
    output [19:0] boot_words_mem_diag,
    output [31:0] diag448_flash,
    output [31:0] diag448_write,
    output [31:0] diag448_read,
    output [2:0] diag448_seen,
    input [3:0] diag_dma_page,
    output [31:0] diag_dma_gpu_data,
    output [31:0] diag_dma_mem_data
);
    wire flash_req_valid,flash_req_ready,flash_rsp_valid;
    wire [21:0] flash_req_addr;
    wire [15:0] flash_rsp_data;
    wire boot_done_mem,boot_fault_mem;
    wire boot_clk = REGISTERED_PHY ? clk_gpu : clk_mem;
    wire boot_rst_n = REGISTERED_PHY ? rst_gpu_n : rst_mem_n;
    wire slow_f_req,slow_f_ready,slow_f_rsp;
    wire [21:0] slow_f_addr;
    wire [15:0] slow_f_data;
    wire slow_b_req,slow_b_ready,slow_b_write,slow_b_rsp;
    wire [19:0] slow_b_addr;
    wire [31:0] slow_b_data,slow_b_read;
    wire [19:0] slow_words;
    generate
        if (REGISTERED_PHY != 0)
            begin : g_boot_cdc
                wire cdc_rst_n = COMMON_FIFO_RESET ? fifo_reset_n : rst_gpu_n;
                Memory_Request_CDC #(.COMMON_FIFO_RESET(1),.REQ_WIDTH(22),.RSP_WIDTH(16)) u_flash_bridge
                    (.slow_clk(clk_gpu),.fast_clk(clk_mem),.rst_n(rst_gpu_n),.fifo_reset_n(cdc_rst_n),
                     .slow_valid(slow_f_req),.slow_ready(slow_f_ready),.slow_request(slow_f_addr),
                     .slow_rsp_valid(slow_f_rsp),.slow_response(slow_f_data),
                     .fast_valid(flash_req_valid),.fast_ready(flash_req_ready),.fast_request(flash_req_addr),
                     .fast_rsp_valid(flash_rsp_valid),.fast_response(flash_rsp_data));
                Memory_Request_CDC #(.COMMON_FIFO_RESET(1),.REQ_WIDTH(53),.RSP_WIDTH(32)) u_boot_bridge
                    (.slow_clk(clk_gpu),.fast_clk(clk_mem),.rst_n(rst_gpu_n),.fifo_reset_n(cdc_rst_n),
                     .slow_valid(slow_b_req),.slow_ready(slow_b_ready),.slow_request({slow_b_write,slow_b_addr,slow_b_data}),
                     .slow_rsp_valid(slow_b_rsp),.slow_response(slow_b_read),
                     .fast_valid(b_req_valid),.fast_ready(b_req_ready),.fast_request({b_req_write,b_req_addr,b_req_wdata}),
                     .fast_rsp_valid(b_rsp_valid),.fast_response(b_rsp_rdata));
                (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg done_meta;
                reg done_sync;
                always @(posedge clk_mem or negedge rst_mem_n)
                    begin
                        if (!rst_mem_n)
                            begin
                                done_meta <= 0; done_sync <= 0;
                            end
                        else
                            begin
                                done_meta <= boot_done_mem; done_sync <= done_meta;
                            end
                    end
                assign boot_done_mem_diag = done_sync;
                assign boot_words_mem_diag = 20'd0; // diagnostico desativado
            end
        else
            begin : g_boot_direct
                assign flash_req_valid=slow_f_req; assign slow_f_ready=flash_req_ready;
                assign flash_req_addr=slow_f_addr; assign slow_f_rsp=flash_rsp_valid;
                assign slow_f_data=flash_rsp_data;
                assign b_req_valid=slow_b_req; assign slow_b_ready=b_req_ready;
                assign b_req_write=slow_b_write; assign b_req_addr=slow_b_addr;
                assign b_req_wdata=slow_b_data; assign slow_b_rsp=b_rsp_valid;
                assign slow_b_read=b_rsp_rdata;
                assign boot_done_mem_diag=boot_done_mem;
                assign boot_words_mem_diag=20'd0;
            end
    endgenerate
    assign words_copied=slow_words;
    // V542: portas legadas constantes; nenhuma sonda sintetizada.
    assign diag448_flash=0;
    assign diag448_write=0;
    assign diag448_read=0;
    assign diag448_seen=0;
    wire [3:0] boot_fault_code;
    Flash_Controller #(
        .WAIT_CYCLES(REGISTERED_PHY ? ((MEM_CLOCK_MHZ+4)/5+4) : 12),
        .RESET_LOW_CYCLES(REGISTERED_PHY ? 3*MEM_CLOCK_MHZ : 128),
        .RESET_RECOVERY_CYCLES(REGISTERED_PHY ? 5*MEM_CLOCK_MHZ : 256),
        .RELEASE_CYCLES(REGISTERED_PHY ? ((MEM_CLOCK_MHZ+19)/20+1) : 0)
    ) u_flash
    (
        .clk(clk_mem),.rst_n(rst_mem_n),
        .req_valid(flash_req_valid),.req_ready(flash_req_ready),
        .req_addr(flash_req_addr),.rsp_valid(flash_rsp_valid),
        .rsp_data(flash_rsp_data),.flash_dq_in(flash_dq_in),
        .flash_word_addr(flash_word_addr),.flash_ce_n(flash_ce_n),
        .flash_oe_n(flash_oe_n),.flash_we_n(flash_we_n),
        .flash_rst_n(flash_rst_n),.flash_wp_n(flash_wp_n)
    );
    Asset_Bootloader #(.ENABLE_BENCHMARK(ENABLE_BENCHMARK)) u_boot
    (
        .clk(boot_clk),.rst_n(boot_rst_n),
        .benchmark_mode(benchmark_mode), .boot_mode_valid(boot_mode_valid),
        .flash_req_valid(slow_f_req),.flash_req_ready(slow_f_ready),
        .flash_req_addr(slow_f_addr),.flash_rsp_valid(slow_f_rsp),
        .flash_rsp_data(slow_f_data),
        .boot_req_valid(slow_b_req),.boot_req_ready(slow_b_ready),
        .boot_req_write(slow_b_write),
        .boot_req_addr(slow_b_addr),.boot_req_wdata(slow_b_data),
        .boot_rsp_valid(slow_b_rsp),.boot_rsp_rdata(slow_b_read),
        .boot_done(boot_done_mem),
        .boot_fault(boot_fault_mem),.fault_code(boot_fault_code),
        .words_copied(slow_words),
        .flash_header_observed(flash_header_observed),
        .fault_expected_data(fault_expected_data),
        .fault_actual_data(fault_actual_data),
        .fault_word_index(fault_word_index),
        .fault_ssram_addr(fault_ssram_addr)
    );
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg boot_done_meta;
    reg boot_done_sync;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg boot_fault_meta;
    reg boot_fault_sync;
    always @(posedge clk_gpu or negedge rst_gpu_n)
    begin
        if (!rst_gpu_n)
        begin
            boot_done_meta <= 1'b0;
            boot_done_sync <= 1'b0;
            boot_fault_meta <= 1'b0;
            boot_fault_sync <= 1'b0;
        end
        else
        begin
            boot_done_meta <= boot_done_mem;
            boot_done_sync <= boot_done_meta;
            boot_fault_meta <= boot_fault_mem;
            boot_fault_sync <= boot_fault_meta;
        end
    end
    assign boot_ready_gpu = boot_done_sync;
    wire dma_start,dma_done,dma_fault,dma_busy;
    wire [19:0] geometry_base_word;
    wire geom_read_valid,geom_read_ready,geom_rsp_valid;
    wire [19:0] geom_read_addr;
    wire [31:0] geom_rsp_data;
    Geometry_SSRAM_Stream #(.ENABLE_ANIMATION(ENABLE_ANIMATION),.FAST_STATIC(FAST_STATIC)) u_geometry_stream
    (
        .clk(clk_gpu),.rst_n(rst_gpu_n),
        .model_ready(model_ready && ((ENABLE_ANIMATION==0) || selected_model<5'd21 || animation_frame_open)),.model_select(selected_model),
        .face_index(geometry_face_index),.face_count(catalog_face_count),
        .geometry_base_word(geometry_base_word),
        .render_start(geometry_render_start),
        .read_req_valid(geom_read_valid),.read_req_ready(geom_read_ready),
        .read_req_addr(geom_read_addr),
        .read_rsp_valid(geom_rsp_valid),.read_rsp_data(geom_rsp_data),
        .face_valid(geometry_face_valid),.face_word(geometry_face_word),
        .fault(geometry_stream_fault),.animation_tick(animation_tick),
        .face_pose(geometry_face_pose),.face_pose_quad(geometry_face_pose_quad)
    );
    wire [4:0] dma_model;
    wire manager_fault;
    Model_Manager u_manager
    (
        .clk(clk_gpu),.rst_n(rst_gpu_n),
        .boot_done_sync(boot_done_sync),.boot_fault_sync(boot_fault_sync),
        .selected_model(selected_model),
        .dma_start(dma_start),.dma_model(dma_model),
        .dma_done(dma_done),.dma_fault(dma_fault),
        .model_ready(model_ready),.load_busy(model_busy),.fault(manager_fault)
    );
    wire gpu_read_valid,gpu_read_ready,gpu_rsp_valid;
    wire [19:0] gpu_read_addr;
    wire [31:0] gpu_rsp_data;
    Model_DMA #(.ENABLE_BENCHMARK(ENABLE_BENCHMARK)) u_dma
    (
        .clk(clk_gpu),.rst_n(rst_gpu_n),.start(dma_start),.model_id(dma_model),
        .benchmark_mode(benchmark_mode), .asset_words(slow_words),
        .read_req_valid(gpu_read_valid),.read_req_ready(gpu_read_ready),
        .read_req_addr(gpu_read_addr),
        .read_rsp_valid(gpu_rsp_valid),.read_rsp_data(gpu_rsp_data),
        .geom_wr_en(geom_wr_en),.geom_wr_addr(geom_wr_addr),
        .geom_wr_data(geom_wr_data),
        .tex_wr_en(tex_wr_en),.tex_wr_addr(tex_wr_addr),
        .tex_wr_data(tex_wr_data),
        .done(dma_done),.fault(dma_fault),.busy(dma_busy),
        .loaded_face_count(catalog_face_count),
        .geometry_base_word(geometry_base_word)
    );
    wire response_ready;
    wire shared_read_valid,shared_read_ready,shared_rsp_valid;
    wire [19:0] shared_read_addr;
    wire [31:0] shared_rsp_data;
    Model_Read_Arbiter_GPU #(.GEOM_WINDOW(FAST_STATIC ? 8 : 1)) u_read_arbiter
    (
        .clk(clk_gpu),.rst_n(rst_gpu_n),
        .dma_req_valid(gpu_read_valid),.dma_req_ready(gpu_read_ready),
        .dma_req_addr(gpu_read_addr),
        .dma_rsp_valid(gpu_rsp_valid),.dma_rsp_data(gpu_rsp_data),
        .geom_req_valid(geom_read_valid),.geom_req_ready(geom_read_ready),
        .geom_req_addr(geom_read_addr),
        .geom_rsp_valid(geom_rsp_valid),.geom_rsp_data(geom_rsp_data),
        .bridge_req_valid(shared_read_valid),.bridge_req_ready(shared_read_ready),
        .bridge_req_addr(shared_read_addr),
        .bridge_rsp_valid(shared_rsp_valid),.bridge_rsp_data(shared_rsp_data)
    );
    assign diag_dma_gpu_data=0;
    assign diag_dma_mem_data=0;
    Model_Read_Bridge #(.COMMON_FIFO_RESET(COMMON_FIFO_RESET)) u_cdc
    (
        .clk_gpu(clk_gpu),.clk_mem(clk_mem),.rst_gpu_n(rst_gpu_n),.fifo_reset_n(fifo_reset_n),
        .gpu_req_valid(shared_read_valid),.gpu_req_ready(shared_read_ready),
        .gpu_req_addr(shared_read_addr),
        .gpu_rsp_valid(shared_rsp_valid),.gpu_rsp_ready(1'b1),
        .gpu_rsp_data(shared_rsp_data),
        .mem_req_valid(d_req_valid),.mem_req_ready(d_req_ready),
        .mem_req_addr(d_req_addr),
        .mem_rsp_valid(d_rsp_valid),.mem_rsp_ready(response_ready),
        .mem_rsp_data(d_rsp_rdata)
    );
    assign error = manager_fault || boot_fault_sync || geometry_stream_fault;
    assign error_code = boot_fault_sync ? boot_fault_code :
                        (manager_fault ? 4'hD :
                         (geometry_stream_fault ? 4'hE : 4'd0));
endmodule
