`timescale 1ns/1ps
// Instancia o Asset_System real da GPU, com as duas bridges novas, PHY e SSRAM.
// Verifica reset durante Flash, copia, sincronizacao de done e contagem no MEM.
module Benchmark_Boot_CDC_TB;
    localparam N=128;
    reg slow=0,fast=0,memclk=0,rxclk=0,rst_n=0;
    always #8.333 slow=~slow;
    always #4.545 fast=~fast;
    initial begin #8.409;forever #4.545 memclk=~memclk;end
    initial begin #7.5;forever #4.545 rxclk=~rxclk;end
    wire [31:0] rx,tx,brdata,bwdata;
    wire bvalid,bready,bwrite,brsp;
    wire [19:0] baddr,words,mem_words;
    wire [21:0] faddr;
    wire fce,foe,frst,fwe,fwp;
    wire [18:0] saddr;
    wire [1:0] sce,ce;
    wire [3:0] sbe,be;
    wire soe,swe,sadsc,sadsp,sadv,sgw,drive,overlap;
    wire oe,we,adsc,adsp,adv,gw,fc,fo,fr,fw,fp;
    wire [26:1] addr;
    wire [31:0] dq,dummy;
    wire done_gpu,done_mem,error;
    wire [3:0] code;
    reg [31:0] image [0:N-1];
    reg [15:0] flash_value;
    reg [31:0] checksum;
    integer i,idx;
    wire rst_slow, rst_fast;
    reg sw16=0, want_mode=0, expect_error=0;
    wire mode,mode_valid;
    wire [21:0] expected_base=want_mode ? 22'h200000 : 22'h080000;
    Boot_Mode_Select selector(.clk(slow),.rst_n(rst_slow),.sw16_async(sw16),.benchmark_mode(mode),.mode_valid(mode_valid));
    Reset_Synchronizer rs(.clk(slow),.rst_n_async(rst_n),.rst_n(rst_slow));
    Reset_Synchronizer rf(.clk(fast),.rst_n_async(rst_n),.rst_n(rst_fast));
    Asset_System #(.MEM_CLOCK_MHZ(110),.REGISTERED_PHY(1),.COMMON_FIFO_RESET(1),.ENABLE_BENCHMARK(1)) dut
        (.benchmark_mode(mode),.boot_mode_valid(mode_valid),.clk_gpu(slow),.clk_mem(fast),.rst_gpu_n(rst_slow),.rst_mem_n(rst_fast),.fifo_reset_n(rst_n),
         .selected_model(5'd0),.geometry_face_index(14'd0),.geometry_render_start(1'b0),
         .geometry_face_valid(),.geometry_face_word(),.geometry_stream_fault(),
         .animation_tick(17'd0),.animation_frame_open(1'b0),.geometry_face_pose(),.geometry_face_pose_quad(),
         .flash_dq_in(rx[15:0]),.flash_word_addr(faddr),.flash_ce_n(fce),.flash_oe_n(foe),
         .flash_we_n(fwe),.flash_rst_n(frst),.flash_wp_n(fwp),
         .b_req_valid(bvalid),.b_req_ready(bready),.b_req_write(bwrite),.b_req_addr(baddr),.b_req_wdata(bwdata),
         .b_rsp_valid(brsp),.b_rsp_rdata(brdata),
         .d_req_valid(),.d_req_ready(1'b0),.d_req_addr(),.d_rsp_valid(1'b0),.d_rsp_rdata(32'd0),
         .geom_wr_en(),.geom_wr_addr(),.geom_wr_data(),.tex_wr_en(),.tex_wr_addr(),.tex_wr_data(),
         .model_ready(),.model_busy(),.boot_ready_gpu(done_gpu),.error(error),.error_code(code),
         .words_copied(words),.flash_header_observed(),.fault_expected_data(),.fault_actual_data(),
         .fault_word_index(),.fault_ssram_addr(),.catalog_face_count(),.boot_done_mem_diag(done_mem),
         .boot_words_mem_diag(mem_words),.diag448_flash(),.diag448_write(),.diag448_read(),.diag448_seen(),
         .diag_dma_page(4'd0),.diag_dma_gpu_data(),.diag_dma_mem_data());
    SSRAM_Controller #(.EXTERNAL_PHY(1)) u_controller
        (.clk(fast),.rst(rst_fast),.req_valid(bvalid),.req_ready(bready),.req_write(bwrite),.req_burst(1'b0),
         .req_addr(baddr),.req_wdata(bwdata),.req_byte_en(4'hF),.rsp_valid(brsp),.rsp_rdata(brdata),
         .ssram_clk(),.ssram_addr(saddr),.ssram_dq(dummy),.ssram_ce_n(sce),.ssram_oe_n(soe),
         .ssram_we_n(swe),.ssram_adsc_n(sadsc),.ssram_adsp_n(sadsp),.ssram_adv_n(sadv),.ssram_gw_n(sgw),
         .ssram_be_n(sbe),.flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
         .phy_rdata(rx),.phy_wdata(tx),.phy_drive(drive));
    Shared_Memory_PHY #(.INDEPENDENT_RX(1)) u_phy
        (.clk(fast),.rst_n(rst_fast),.rx_clk(rxclk),.s_addr(saddr),.s_ce_n(sce),.s_be_n(sbe),
         .s_oe_n(soe),.s_we_n(swe),.s_adsc_n(sadsc),.s_adsp_n(sadsp),.s_adv_n(sadv),.s_gw_n(sgw),
         .s_wdata(tx),.s_drive(drive),.rdata(rx),.f_addr(faddr),.f_ce_n(fce),.f_oe_n(foe),.f_rst_n(frst),.overlap(overlap),
         .FS_ADDR(addr),.FS_DQ(dq),.SSRAM_BE(be),.SSRAM0_CE_N(ce[0]),.SSRAM1_CE_N(ce[1]),
         .SSRAM_OE_N(oe),.SSRAM_WE_N(we),.SSRAM_ADSC_N(adsc),.SSRAM_ADSP_N(adsp),.SSRAM_ADV_N(adv),.SSRAM_GW_N(gw),
         .FL_CE_N(fc),.FL_OE_N(fo),.FL_RST_N(fr),.FL_WE_N(fw),.FL_WP_N(fp));
    SSRAM_ISSI_Model ram(.clk(memclk),.addr(addr[20:2]),.dq(dq),.ce_n(ce),
         .oe_n(oe),.we_n(we),.adsc_n(adsc),.adsp_n(adsp),.adv_n(adv),.gw_n(gw),.be_n(be));
    always @(*)
        begin
            idx=(addr[22:1]-expected_base)>>1;
            flash_value=16'hxxxx;
            if(idx>=0 && idx<N) flash_value=addr[1]?image[idx][31:16]:image[idx][15:0];
        end
    assign #(150,150,35) dq[15:0]=(!fc && !fo && fr)?flash_value:16'bz;
    always @(posedge fast)
        if(rst_n)
            begin
                if (!fc && (addr[22:1] < expected_base || addr[22:1] >= expected_base+2*N)) $fatal(1,"FAIL_BENCH_BOOT wrong flash base");
                if(overlap || (!fc && ce!=2'b11)) $fatal(1,"FAIL_V541 GPU boot bus overlap");
                if(done_mem && words!=N) $fatal(1,"FAIL_V541 GPU boot premature MEM done");
            end
    always @(posedge slow)
        if(rst_slow) begin
            if(error && !expect_error) $fatal(1,"FAIL_BENCH_BOOT error %h",code);
            if(!mode_valid && dut.slow_f_req) $fatal(1,"FAIL_BENCH_BOOT request before selection");
            if(mode_valid && mode!==want_mode) $fatal(1,"FAIL_BENCH_BOOT mode changed");
        end
    task boot_case;
        input mode_wanted;
        input bad_count;
        input interrupt;
        begin
            @(negedge slow); rst_n=0; sw16=mode_wanted; want_mode=mode_wanted; expect_error=bad_count;
            image[0]=32'h41555047;image[1]=N;image[3]=bad_count ? 32'd11 : (mode_wanted ? 32'd10 : 32'd25);checksum=0;
            for(i=4;i<N;i=i+1) begin image[i]=32'hA1DE56F3^(i*32'h7631AC09)^{31'd0,mode_wanted};checksum=checksum+image[i];end
            image[2]=checksum;
            repeat(12) @(negedge slow);rst_n=1;
            wait(mode_valid);@(negedge slow); sw16=~mode_wanted;
            if(interrupt) begin
                wait(words>=5);wait(!fc);@(negedge slow);rst_n=0;sw16=mode_wanted;
                repeat(12) @(negedge slow);rst_n=1;
                wait(mode_valid);@(negedge slow);sw16=~mode_wanted;
            end
            if(bad_count) begin
                wait(error);@(negedge slow);
                if(code!==4'd4 || done_gpu || done_mem) $fatal(1,"FAIL_BENCH_BOOT invalid count not rejected");
            end else begin
                wait(done_gpu && done_mem);@(negedge slow);
                if(words!=N || mem_words!=0 || error) $fatal(1,"FAIL_BENCH_BOOT counters");
                for(i=0;i<N;i=i+1)
                    if(ram.mem[20'h20000+i]!==image[i]) $fatal(1,"FAIL_BENCH_BOOT word %d",i);
            end
        end
    endtask
    initial begin
        boot_case(0,0,0);
        boot_case(1,0,1);
        boot_case(1,1,0);
        boot_case(0,0,0);
        $display("PASS_BENCH_BOOT_CDC both_bases latch reset count_reject readback");$stop;
    end
    initial begin #20000000;$fatal(1,"FAIL_BENCH_BOOT watchdog");end
endmodule
