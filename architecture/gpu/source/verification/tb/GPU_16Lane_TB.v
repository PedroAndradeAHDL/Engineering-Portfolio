`timescale 1ns/1ps
// Real GPU structural path with one known projected triangle and full clear.
// Constant UV/texture isolate geometry and validate every physical pixel.
module GPU_16Lane_TB;
    reg clk_gpu=0,clk_mem=0,clk_vga=0,rst=0;
    always #10.000 clk_gpu=~clk_gpu;
    always #4.545 clk_mem=~clk_mem;
    always #12.5 clk_vga=~clk_vga;
    reg mclk=0,rxclk=0;
    initial begin #8.409;forever #4.545 mclk=~mclk;end
    initial begin #7.5;forever #4.545 rxclk=~rxclk;end
    wire rst_g,rst_m,rst_v;
    Reset_Synchronizer rg(.clk(clk_gpu),.rst_n_async(rst),.rst_n(rst_g));
    Reset_Synchronizer rm(.clk(clk_mem),.rst_n_async(rst),.rst_n(rst_m));
    Reset_Synchronizer rv(.clk(clk_vga),.rst_n_async(rst),.rst_n(rst_v));
    reg clear=0,start=0,frame_complete=0,tex_wr=0;
    wire ready,busy,done,draw_valid,swapped,zfault,fault,underflow;
    wire oe,we,adsc,adsp,adv,gw;
    wire raw_oe,raw_we,raw_adsc,raw_adsp,raw_adv,raw_gw,drive;
    wire [1:0] raw_ce;
    wire [3:0] raw_be;
    wire [31:0] rx_data,tx_data,dummy_dq,dq;
    wire [18:0] raw_addr,addr;
    wire [26:1] pin_addr;
    assign addr=pin_addr[20:2];
    wire [1:0] ce;
    wire [3:0] be;
    GPU #(.RASTER_LANES(16),.EXTERNAL_PHY(1),.COMMON_FIFO_RESET(1)) dut
    (
        .clk(clk_gpu),.clk_vga(clk_vga),.clk_mem(clk_mem),.rst(rst_g),.rst_vga(rst_v),.rst_mem(rst_m),.fifo_reset_n(rst),
        .diag_mode(2'd0),.diag_boot_done_mem(1'b1),.diag_boot_words_copied(20'd0),.diag_engine_counts(),.diag_arbit_counts(),
        .frame_complete(frame_complete),.frame_swapped(swapped),.video_underflow(underflow),.mem_fault(fault),.z_fault(zfault),
        .clear_frame(clear),.start(start),.theta(10'd0),.model_select(5'd0),.light_override_valid(1'b1),.light_override_intensity(17'h10000),
        .camera_z_live(32'sd0),.rotate_y_live(1'b0),
        .v1x(32'sd0),.v1y(32'sd0),.v1z(32'sd262144),
        .v2x(32'sd16384),.v2y(32'sd0),.v2z(32'sd262144),
        .v3x(32'sd0),.v3y(-32'sd16384),.v3z(32'sd262144),
        .u0(32'sd0),.u1(32'sd0),.u2(32'sd0),.v0(32'sd0),.v1(32'sd0),.v2(32'sd0),
        .normal_x(32'sd0),.normal_y(32'sd0),.normal_z(32'sd65536),.light_x(32'sd0),.light_y(32'sd0),.light_z(32'sd65536),
        .ready(ready),.busy(busy),.done(done),.draw_valid(draw_valid),
        .vga_hsync(),.vga_vsync(),.vga_rgb332(),.vga_pixel_x(),.vga_pixel_y(),.vga_pixel_active(),
        .ssram_clk(),.ssram_addr(raw_addr),.ssram_dq(dummy_dq),.phy_rdata(rx_data),.phy_wdata(tx_data),.phy_drive(drive),
        .ssram_ce_n(raw_ce),.ssram_oe_n(raw_oe),.ssram_we_n(raw_we),.ssram_adsc_n(raw_adsc),.ssram_adsp_n(raw_adsp),.ssram_adv_n(raw_adv),.ssram_gw_n(raw_gw),.ssram_be_n(raw_be),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .asset_b_req_valid(1'b0),.asset_b_req_ready(),.asset_b_req_write(1'b0),.asset_b_req_addr(20'd0),.asset_b_req_wdata(32'd0),.asset_b_rsp_valid(),.asset_b_rsp_rdata(),
        .asset_d_req_valid(1'b0),.asset_d_req_ready(),.asset_d_req_addr(20'd0),.asset_d_rsp_valid(),.asset_d_rsp_rdata(),
        .asset_tex_wr_en(tex_wr),.asset_tex_wr_addr(12'd0),.asset_tex_wr_data(32'hE3E3E3E3)
    );
    Shared_Memory_PHY #(.INDEPENDENT_RX(1)) u_phy
    (.clk(clk_mem),.rx_clk(rxclk),.rst_n(rst_m),.s_addr(raw_addr),.s_ce_n(raw_ce),.s_be_n(raw_be),
     .s_oe_n(raw_oe),.s_we_n(raw_we),.s_adsc_n(raw_adsc),.s_adsp_n(raw_adsp),.s_adv_n(raw_adv),.s_gw_n(raw_gw),
     .s_wdata(tx_data),.s_drive(drive),.rdata(rx_data),.f_addr(22'd0),.f_ce_n(1'b1),.f_oe_n(1'b1),.f_rst_n(1'b1),.overlap(),
     .FS_ADDR(pin_addr),.FS_DQ(dq),.SSRAM_BE(be),.SSRAM0_CE_N(ce[0]),.SSRAM1_CE_N(ce[1]),
     .SSRAM_OE_N(oe),.SSRAM_WE_N(we),.SSRAM_ADSC_N(adsc),.SSRAM_ADSP_N(adsp),.SSRAM_ADV_N(adv),.SSRAM_GW_N(gw),
     .FL_CE_N(),.FL_OE_N(),.FL_WE_N(),.FL_RST_N(),.FL_WP_N());
    SSRAM_ISSI_Model #(.ALLOW_BURST(1)) ram
    (.clk(mclk),.addr(addr),.dq(dq),.ce_n(ce),.oe_n(oe),.we_n(we),.adsc_n(adsc),.adsp_n(adsp),.adv_n(adv),.gw_n(gw),.be_n(be));
    // FIX03: directed test of every group, slice boundary, masked writes,
    // concurrent independent read/write, stalls, invalid address and clear.
    reg z_clear=0,z_rd=0,z_wr=0,z_test_done=0;
    reg [16:0] z_ra=0,z_wa=0;
    reg [63:0] z_wdata=0;
    reg [3:0] z_mask=0;
    wire z_cb,z_cd,z_ready,z_rr,z_rv,z_re,z_wr_ready,z_wv,z_we;
    wire [63:0] z_q;
    Z_Buffer_BRAM #(.WORDS(30000),.PARALLEL_RW(1)) z_direct
    (.clk(clk_gpu),.rst(rst_g),.clear_start(z_clear),.clear_busy(z_cb),.clear_done(z_cd),.ready(z_ready),
     .rd_req(z_rd),.rd_ready(z_rr),.rd_addr(z_ra),.rd_rsp_valid(z_rv),.rd_data(z_q),.rd_error(z_re),
     .wr_req(z_wr),.wr_ready(z_wr_ready),.wr_addr(z_wa),.wr_data(z_wdata),.wr_mask(z_mask),.wr_rsp_valid(z_wv),.wr_error(z_we));
    function [63:0] z_pattern;
        input integer addr;
        integer lane;
        reg [8:0] code;
        begin
            for(lane=0;lane<4;lane=lane+1)
            begin
                code=(addr+lane*37)%511;
                z_pattern[16*lane+:16]={7'd0,code};
            end
        end
    endfunction
    function [63:0] z_encode;
        input [63:0] codes;
        integer lane;
        begin
            for(lane=0;lane<4;lane=lane+1)
                z_encode[16*lane+:16]=codes[16*lane+:16]<<4;
        end
    endfunction
    integer zi;
    reg [63:0] held_z;
    initial
    begin
        wait(rst_g); @(negedge clk_gpu);
        z_clear=1; @(negedge clk_gpu); z_clear=0;
        wait(z_cd); @(negedge clk_gpu);
        // Check clear throughout, while writing the preceding address.
        for(zi=0;zi<30000;zi=zi+1)
        begin
            z_rd=1;z_ra=zi;
            z_wr=(zi!=0);z_wa=(zi==0)?0:zi-1;
            z_mask=4'hf;z_wdata=z_encode(z_pattern(zi-1));
            #1;
            if(!z_rr || (z_wr&&!z_wr_ready)) $fatal(1,"FAIL_Z9 ready addr=%0d",zi);
            @(negedge clk_gpu);
            if(z_rv!==1'b1 || z_re!==1'b0 || z_q!=={4{16'd511}} || (zi!=0 && (z_wv!==1'b1 || z_we!==1'b0)))
                $fatal(1,"FAIL_Z9 clear/concurrent addr=%0d q=%h",zi,z_q);
        end
        z_rd=0;z_wr=1;z_wa=29999;z_wdata=z_encode(z_pattern(29999));
        @(negedge clk_gpu);z_wr=0;
        // Read all addresses in reverse order (including every slice crossing).
        for(zi=29999;zi>=0;zi=zi-1)
        begin
            z_rd=1;z_ra=zi;
            @(negedge clk_gpu);
            if(z_rv!==1'b1 || z_re!==1'b0 || z_q!==z_pattern(zi))
                $fatal(1,"FAIL_Z9 alias addr=%0d q=%h exp=%h",zi,z_q,z_pattern(zi));
        end
        z_rd=0;held_z=z_q;z_ra=17'd29999;
        repeat(3) begin @(negedge clk_gpu);if(z_rv!==0 || z_q!==held_z)$fatal(1,"FAIL_Z9 hold");end
        z_wr=1;z_wa=17'd1024;z_mask=4'b0101;z_wdata={4{16'h1fe0}};
        @(negedge clk_gpu);z_wr=0;z_rd=1;z_ra=17'd1024;
        @(negedge clk_gpu);held_z=z_pattern(1024);held_z[15:0]=16'd510;held_z[47:32]=16'd510;
        if(z_q!==held_z)$fatal(1,"FAIL_Z9 mask q=%h exp=%h",z_q,held_z);
        // Same-address read/write must block write; invalid accesses must error.
        z_wr=1;z_wa=z_ra;#1;if(z_wr_ready!==0)$fatal(1,"FAIL_Z9 collision");
        @(negedge clk_gpu);z_wr=0;z_ra=17'd30000;
        @(negedge clk_gpu);if(z_re!==1||z_rv!==1)$fatal(1,"FAIL_Z9 invalid read");
        z_rd=0;z_wr=1;z_wa=17'd30000;
        @(negedge clk_gpu);if(z_we!==1||z_wv!==1)$fatal(1,"FAIL_Z9 invalid write");
        z_wr=0;z_test_done=1;
        $display("PASS_Z9_SEGMENTS groups=30000 clear mask hold concurrent bounds");
    end
    integer i,j,x,y,pixels;
    reg [31:0] exp_word;
    always @(negedge clk_mem)
        if(rst_m && (fault || underflow || zfault)) $fatal(1,"FAIL_GPU fault");
    initial
    begin
        repeat(10) @(negedge clk_gpu);rst=1;
        wait(rst_g&&rst_m&&rst_v);repeat(5) @(negedge clk_gpu);
        tex_wr=1;@(negedge clk_gpu);tex_wr=0;
        clear=1;@(negedge clk_gpu);clear=0;
        wait(ready);@(negedge clk_gpu);start=1;@(negedge clk_gpu);start=0;
        wait(done);@(negedge clk_gpu);
        if(!draw_valid) $fatal(1,"FAIL_GPU triangle rejected");
        // Identical triangle at the same Z must not overwrite its pixels.
        wait(ready);@(negedge clk_gpu);start=1;@(negedge clk_gpu);start=0;
        wait(done);@(negedge clk_gpu);
        frame_complete=1;wait(swapped);@(negedge clk_gpu);frame_complete=0;
        pixels=0;
        for(i=0;i<120000;i=i+1)
        begin
            exp_word=32'h72727272;
            y=i/200;
            for(j=0;j<4;j=j+1)
            begin
                x=(i%200)*4+j;
                // Vertices (400,300),(425,300),(400,325), top/left included.
                if(x>=400 && y>=300 && x+y<725)
                begin exp_word[j*8+:8]=8'hE3;pixels=pixels+1;end
            end
            if(ram.mem[524288+i]!==exp_word) $fatal(1,"FAIL_GPU word=%0d got=%h exp=%h",i,ram.mem[524288+i],exp_word);
        end
        if(pixels!=325) $fatal(1,"FAIL_GPU oracle count=%0d",pixels);
        wait(z_test_done);
        $display("PASS_GPU_16LANE physical_frame=OK pixels=325 words=120000");$stop;
    end
    initial begin #100000000;$fatal(1,"FAIL_GPU watchdog");end
endmodule
