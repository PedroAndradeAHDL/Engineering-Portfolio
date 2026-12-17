`timescale 1ns/1ps
// Actual 16-lane GPU, vendor RAM model, physical SSRAM and independent pixel oracle.
// Eight in-order faces with different geometry, UV, light and Z; no per-face wait.
module GPU_Triangle_Pipeline_TB;
    reg clk_gpu=0,clk_mem=0,clk_vga=0,rst=0;
    always #8.333 clk_gpu=~clk_gpu;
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
    reg signed [31:0] vx0=0,vx1=0,vx2=0,vy2=0,vz=0,uv=0;
    reg [16:0] intensity=0;
    reg [11:0] tex_addr=0;
    reg [31:0] tex_data=0;
    integer submitted=0,retired=0,vs_rs_overlap=0,ts_rs_overlap=0;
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
        .clear_frame(clear),.start(start),.theta(10'd0),.model_select(5'd0),.light_override_valid(1'b1),.light_override_intensity(intensity),
        .camera_z_live(32'sd0),.rotate_y_live(1'b0),
        .v1x(vx0),.v1y(32'sd0),.v1z(vz),
        .v2x(vx1),.v2y(32'sd0),.v2z(vz),
        .v3x(vx2),.v3y(vy2),.v3z(vz),
        .u0(uv),.u1(uv),.u2(uv),.v0(32'sd0),.v1(32'sd0),.v2(32'sd0),
        .normal_x(32'sd0),.normal_y(32'sd0),.normal_z(32'sd65536),.light_x(32'sd0),.light_y(32'sd0),.light_z(32'sd65536),
        .ready(ready),.busy(busy),.done(done),.draw_valid(draw_valid),
        .vga_hsync(),.vga_vsync(),.vga_rgb332(),.vga_pixel_x(),.vga_pixel_y(),.vga_pixel_active(),
        .ssram_clk(),.ssram_addr(raw_addr),.ssram_dq(dummy_dq),.phy_rdata(rx_data),.phy_wdata(tx_data),.phy_drive(drive),
        .ssram_ce_n(raw_ce),.ssram_oe_n(raw_oe),.ssram_we_n(raw_we),.ssram_adsc_n(raw_adsc),.ssram_adsp_n(raw_adsp),.ssram_adv_n(raw_adv),.ssram_gw_n(raw_gw),.ssram_be_n(raw_be),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .asset_b_req_valid(1'b0),.asset_b_req_ready(),.asset_b_req_write(1'b0),.asset_b_req_addr(20'd0),.asset_b_req_wdata(32'd0),.asset_b_rsp_valid(),.asset_b_rsp_rdata(),
        .asset_d_req_valid(1'b0),.asset_d_req_ready(),.asset_d_req_addr(20'd0),.asset_d_rsp_valid(),.asset_d_rsp_rdata(),
        .asset_tex_wr_en(tex_wr),.asset_tex_wr_addr(tex_addr),.asset_tex_wr_data(tex_data)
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
    task face;
        input integer base_x,width,depth,texture_u,light;
        begin
            wait(ready);@(negedge clk_gpu);
            vx0=base_x;vx1=base_x+width;vx2=base_x;vy2=-width;vz=depth;
            uv=texture_u;intensity=light;start=1;
            @(negedge clk_gpu);start=0;
        end
    endtask
    integer as_rs_overlap=0, clear_geom_overlap=0;
    always @(posedge clk_gpu)
        if(rst_g)
            begin
                if(start && ready) submitted<=submitted+1;
                if((dut.z_clear_busy || dut.fb_clear_busy) && dut.vertex_busy) clear_geom_overlap<=clear_geom_overlap+1;
                if((dut.z_clear_busy || dut.fb_clear_busy) && dut.raster_start) $fatal(1,"FAIL_PIPE raster before clear");
                if(done)
                    begin
                        if(retired>=submitted || draw_valid!==((retired!=1)&&(retired!=5)))
                            $fatal(1,"FAIL_PIPE physical retirement=%0d draw_valid=%b",retired,draw_valid);
                        retired<=retired+1;
                    end
                if(dut.vertex_busy && dut.raster_busy) vs_rs_overlap<=vs_rs_overlap+1;
                if(dut.setup_busy && dut.raster_busy) ts_rs_overlap<=ts_rs_overlap+1;
                if(dut.profile_attr_active && dut.raster_busy && !dut.profile_attr_wait) as_rs_overlap<=as_rs_overlap+1;
            end
    always @(negedge clk_mem)
        if(rst_m && (fault || underflow || zfault)) $fatal(1,"FAIL_PIPE physical fault");
    integer i,j,x,y,pixels;
    reg [31:0] exp_word;
    reg [7:0] color;
    initial
        begin
            repeat(10) @(negedge clk_gpu);rst=1;
            wait(rst_g&&rst_m&&rst_v);repeat(5) @(negedge clk_gpu);
            tex_wr=1;tex_addr=0;tex_data=32'hE3E3E3E3;
            @(negedge clk_gpu);tex_addr=1;tex_data=32'h1C1C1C1C;
            @(negedge clk_gpu);tex_wr=0;
            clear=1;@(negedge clk_gpu);clear=0;
            face(0,65536,262144,0,65536);       // big, E3 (400,300)..(500,400)
            face(0,16384,0,2048,32768);        // invalid near plane
            face(98304,16384,262144,2048,32768);// disjoint green half = 10, x=550
            face(0,65536,262144,2048,65536);    // equal depth: may not overwrite
            face(0,8192,131072,2048,65536);     // nearer green, 25x25
            face(0,0,262144,0,65536);           // degenerate
            face(0,32768,524288,0,32768);       // farther, must fail depth
            face(-65536,16384,262144,0,32768);  // disjoint E3 half = 82, x=300
            wait(!busy);@(negedge clk_gpu);
            // done is registered on the edge busy falls; observe its retirement.
            @(negedge clk_gpu);
            if(submitted!=8 || retired!=8 || vs_rs_overlap==0 || ts_rs_overlap==0 || as_rs_overlap==0 || clear_geom_overlap==0)
                $fatal(1,"FAIL_PIPE actual overlap/retire submitted=%0d retired=%0d VSRS=%0d TSRS=%0d",submitted,retired,vs_rs_overlap,ts_rs_overlap);
            frame_complete=1;wait(swapped);@(negedge clk_gpu);frame_complete=0;
            pixels=0;
            for(i=0;i<120000;i=i+1)
                begin
                    exp_word=32'h72727272;y=i/200;
                    for(j=0;j<4;j=j+1)
                        begin
                            x=(i%200)*4+j;color=8'h72;
                            if(x>=400 && y>=300 && x+y<800) color=8'hE3;
                            if(x>=400 && y>=300 && x+y<725) color=8'h1C;
                            if(x>=550 && y>=300 && x+y<875) color=8'h10;
                            if(x>=300 && y>=300 && x+y<625) color=8'h82;
                            if(color!=8'h72) pixels=pixels+1;
                            exp_word[j*8+:8]=color;
                        end
                    if(ram.mem[524288+i]!==exp_word)
                        $fatal(1,"FAIL_PIPE physical word=%0d got=%h expected=%h",i,ram.mem[524288+i],exp_word);
                end
            if(pixels!=5700) $fatal(1,"FAIL_PIPE oracle pixels=%0d",pixels);
            $display("PASS_GPU_TRIANGLE_PIPELINE faces=8 words=120000 attr_overlap exact_pixels ordered_z_light_uv");
            $display("OVERLAP_VS_RS=%0d OVERLAP_TS_RS=%0d OVERLAP_AS_RS=%0d",vs_rs_overlap,ts_rs_overlap,as_rs_overlap);$stop;
        end
    initial begin #100000000;$fatal(1,"FAIL_PIPE watchdog");end
endmodule
