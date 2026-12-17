`timescale 1ns/1ps
// Bench integrado DMA textura + arbiter GPU30 + streaming SSRAM.
// V530: compara TODAS as 90590 faces dos 21 modelos no mapa SSRAM duplo.
module PHY_Assets_TB;
    reg clk=0;
    always #10.000 clk=~clk;
    reg clk_mem=0;
    always #4.545 clk_mem=~clk_mem;
    reg rst_n=0,start=0,model_ready=0,render_start=0;
    reg [4:0] model_id=0;
    reg [13:0] face_index=0;
    wire dma_req_valid,dma_req_ready,dma_rsp_valid;
    wire [19:0] dma_req_addr;
    wire [31:0] dma_rsp_data;
    wire geom_wr_en,tex_wr_en;
    wire [13:0] geom_wr_addr,loaded_face_count;
    wire [223:0] geom_wr_data;
    wire [11:0] tex_wr_addr;
    wire [31:0] tex_wr_data;
    wire dma_done,dma_fault,dma_busy;
    wire [19:0] geometry_base_word;
    wire geom_req_valid,geom_req_ready,geom_rsp_valid,face_valid,geom_fault;
    wire [19:0] geom_req_addr;
    wire [31:0] geom_rsp_data;
    wire [223:0] face_word;
    wire bus_req_valid,bus_req_ready,bus_rsp_valid;
    wire [19:0] bus_req_addr;
    wire [31:0] bus_rsp_data;
    wire d_req,d_ready,d_rsp,d_rsp_ready;
    wire [19:0] d_addr;
    wire [31:0] d_data;
    reg mclk=0;
    initial begin #8.409; forever #4.545 mclk=~mclk; end
    reg rxclk=0;
    initial begin #7.5; forever #4.545 rxclk=~rxclk; end
    wire oe,we,adsc,adsp,adv,gw;
    wire raw_oe,raw_we,raw_adsc,raw_adsp,raw_adv,raw_gw,drive;
    wire [1:0] raw_ce;
    wire [3:0] raw_be;
    wire [31:0] rx_data,tx_data,dummy_dq;
    wire [18:0] raw_addr;
    wire [26:1] pin_addr;
    wire [18:0] addr;
    assign addr=pin_addr[20:2];
    wire [31:0] dq;
    wire [1:0] ce;
    wire [3:0] be;
    integer tick=0,model,face,j,cycles,texels=0,geom_reads=0,dma_reads=0;
    integer counts[0:24];
    reg [31:0] rom[0:768281];
    reg [223:0] expected;
    Model_Read_Bridge bridge
    (
        .clk_gpu(clk),.clk_mem(clk_mem),.rst_gpu_n(rst_n),
        .gpu_req_valid(bus_req_valid),.gpu_req_ready(bus_req_ready),.gpu_req_addr(bus_req_addr),
        .gpu_rsp_valid(bus_rsp_valid),.gpu_rsp_ready(1'b1),.gpu_rsp_data(bus_rsp_data),
        .mem_req_valid(d_req),.mem_req_ready(d_ready),.mem_req_addr(d_addr),
        .mem_rsp_valid(d_rsp),.mem_rsp_ready(d_rsp_ready),.mem_rsp_data(d_data)
    );
    // Same top-level path as the hardware, with framebuffer idle in this test.
    SSRAM_Framebuffer_System #(.USE_BOOT_SYSTEM(1),.EXTERNAL_PHY(1)) fb
    (
        .clk_gpu(clk),.clk_mem(clk_mem),.clk_vga(clk_mem),
        .diag_mode(2'b00),.diag_boot_done_mem(1'b1),.diag_boot_words_copied(20'd0),
        .diag_engine_counts(),.diag_arbit_counts(),.rst_gpu(rst_n),.rst_mem(rst_n),.rst_vga(rst_n),
        .fb_clear_start(1'b0),.fb_clear_busy(),.fb_clear_done(),.fb_ready(),
        .fb_wr_en(1'b0),.fb_wr_addr(17'd0),.fb_wr_data(32'd0),.fb_wr_mask(4'd0),
        .frame_complete(1'b0),.frame_swapped(),.vga_hsync(),.vga_vsync(),.vga_rgb332(),
        .vga_pixel_x(),.vga_pixel_y(),.vga_pixel_active(),.video_underflow(),.mem_fault(),
        .ssram_clk(),.ssram_addr(raw_addr),.ssram_dq(dummy_dq),.ssram_ce_n(raw_ce),.ssram_oe_n(raw_oe),.ssram_we_n(raw_we),
        .ssram_adsc_n(raw_adsc),.ssram_adsp_n(raw_adsp),.ssram_adv_n(raw_adv),.ssram_gw_n(raw_gw),.ssram_be_n(raw_be),
        .phy_rdata(rx_data),.phy_wdata(tx_data),.phy_drive(drive),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .asset_b_req_valid(1'b0),.asset_b_req_ready(),.asset_b_req_write(1'b0),.asset_b_req_addr(20'd0),
        .asset_b_req_wdata(32'd0),.asset_b_rsp_valid(),.asset_b_rsp_rdata(),
        .asset_d_req_valid(d_req),.asset_d_req_ready(d_ready),.asset_d_req_addr(d_addr),
        .asset_d_rsp_valid(d_rsp),.asset_d_rsp_rdata(d_data)
    );
    Shared_Memory_PHY #(.INDEPENDENT_RX(1)) u_phy
    (.clk(clk_mem),.rx_clk(rxclk),.rst_n(rst_n),.s_addr(raw_addr),.s_ce_n(raw_ce),.s_be_n(raw_be),
     .s_oe_n(raw_oe),.s_we_n(raw_we),.s_adsc_n(raw_adsc),.s_adsp_n(raw_adsp),.s_adv_n(raw_adv),.s_gw_n(raw_gw),
     .s_wdata(tx_data),.s_drive(drive),.rdata(rx_data),.f_addr(22'd0),.f_ce_n(1'b1),.f_oe_n(1'b1),.f_rst_n(1'b1),.overlap(),
     .FS_ADDR(pin_addr),.FS_DQ(dq),.SSRAM_BE(be),.SSRAM0_CE_N(ce[0]),.SSRAM1_CE_N(ce[1]),
     .SSRAM_OE_N(oe),.SSRAM_WE_N(we),.SSRAM_ADSC_N(adsc),.SSRAM_ADSP_N(adsp),.SSRAM_ADV_N(adv),.SSRAM_GW_N(gw),
     .FL_CE_N(),.FL_OE_N(),.FL_WE_N(),.FL_RST_N(),.FL_WP_N());
    SSRAM_ISSI_Model #(.INIT_ASSETS(1),.ALLOW_BURST(1),.INTERLEAVED(1)) ram
    (.clk(mclk),.addr(addr),.dq(dq),.ce_n(ce),.oe_n(oe),.we_n(we),.adsc_n(adsc),.adsp_n(adsp),.adv_n(adv),.gw_n(gw),.be_n(be));
    always @(posedge clk_mem)
    if(rst_n)
    begin
        if(d_rsp && !d_rsp_ready) $fatal(1,"FAIL_ASSETS response FIFO overflow");
        if(d_req && d_ready && !((d_addr >= 20'h20000 && d_addr <= 20'h7FFFF) || d_addr >= 20'hA0000))
            $fatal(1,"FAIL_ASSETS invalid physical address %h",d_addr);
    end
    initial
    begin
        $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        counts[0]=6;
        counts[1]=56;
        counts[2]=92;
        counts[3]=2980;
        counts[4]=528;
        counts[5]=960;
        counts[6]=2208;
        counts[7]=3968;
        counts[8]=9024;
        counts[9]=2240;
        counts[10]=5438;
        counts[11]=5138;
        counts[12]=7684;
        counts[13]=4478;
        counts[14]=6552;
        counts[15]=5242;
        counts[16]=296;
        counts[17]=3346;
        counts[18]=1172;
        counts[19]=7464;
        counts[20]=7464;
        counts[21]=3668;
        counts[22]=4916;
        counts[23]=3514;
        counts[24]=2156;

        if (rom[3] !== 32'd25 || rom[1] !== 32'd768282)
            $fatal(1,"V528 invalid ROM header");
    end
    Model_DMA u_dma
    (.benchmark_mode(1'b0),.asset_words(20'd0),
        .clk(clk),.rst_n(rst_n),.start(start),.model_id(model_id),
        .read_req_valid(dma_req_valid),.read_req_ready(dma_req_ready),
        .read_req_addr(dma_req_addr),.read_rsp_valid(dma_rsp_valid),
        .read_rsp_data(dma_rsp_data),
        .geom_wr_en(geom_wr_en),.geom_wr_addr(geom_wr_addr),
        .geom_wr_data(geom_wr_data),.tex_wr_en(tex_wr_en),
        .tex_wr_addr(tex_wr_addr),.tex_wr_data(tex_wr_data),
        .done(dma_done),.fault(dma_fault),.busy(dma_busy),
        .loaded_face_count(loaded_face_count),
        .geometry_base_word(geometry_base_word)
    );
    Geometry_SSRAM_Stream u_stream
    (
        .animation_tick(17'd0),.face_pose(),.face_pose_quad(),
        .clk(clk),.rst_n(rst_n),.model_ready(model_ready),
        .model_select(model_id),.face_index(face_index),
        .face_count(loaded_face_count),.geometry_base_word(geometry_base_word),
        .render_start(render_start),
        .read_req_valid(geom_req_valid),.read_req_ready(geom_req_ready),
        .read_req_addr(geom_req_addr),.read_rsp_valid(geom_rsp_valid),
        .read_rsp_data(geom_rsp_data),.face_valid(face_valid),
        .face_word(face_word),.fault(geom_fault)
    );
    Model_Read_Arbiter_GPU u_arbiter
    (
        .clk(clk),.rst_n(rst_n),
        .dma_req_valid(dma_req_valid),.dma_req_ready(dma_req_ready),
        .dma_req_addr(dma_req_addr),.dma_rsp_valid(dma_rsp_valid),
        .dma_rsp_data(dma_rsp_data),
        .geom_req_valid(geom_req_valid),.geom_req_ready(geom_req_ready),
        .geom_req_addr(geom_req_addr),.geom_rsp_valid(geom_rsp_valid),
        .geom_rsp_data(geom_rsp_data),
        .bridge_req_valid(bus_req_valid),.bridge_req_ready(bus_req_ready),
        .bridge_req_addr(bus_req_addr),
        .bridge_rsp_valid(bus_rsp_valid),.bridge_rsp_data(bus_rsp_data)
    );
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            tick <= 0;
            texels <= 0;
            geom_reads <= 0;
            dma_reads <= 0;
        end
        else
        begin
            tick <= tick+1;
            if (geom_wr_en)
                $fatal(1,"V528 geometry was copied to BRAM");
            if (tex_wr_en)
            begin
                if (tex_wr_addr !== texels[11:0] ||
                    tex_wr_data !== rom[rom[6+model*4]+texels])
                    $fatal(1,"V528 texture model=%0d texel=%0d",model,texels);
                texels <= texels+1;
            end
            if (geom_req_valid && geom_req_ready)
                geom_reads <= geom_reads+1;
            if (dma_req_valid && dma_req_ready)
                dma_reads <= dma_reads+1;
        end
    end
    task run_model;
        input integer mid;
        integer old_geom,old_dma,timeout;
        begin
            @(negedge clk);
            model=mid;
            model_id=mid[4:0];
            model_ready=0;
            render_start=0;
            face_index=0;
            old_geom=geom_reads;
            old_dma=dma_reads;
            start=1;
            @(negedge clk);start=0;
            begin : DMA_WAIT
                for(timeout=0;timeout<200000;timeout=timeout+1)
                begin
                    @(negedge clk);
                    if (dma_fault) $fatal(1,"V528 DMA fault model=%0d",mid);
                    if (dma_done) disable DMA_WAIT;
                end
                $fatal(1,"V528 DMA timeout model=%0d",mid);
            end
            if (texels != 4096 || loaded_face_count != counts[mid] ||
                geometry_base_word != rom[4+4*mid] ||
                dma_reads-old_dma != 4100)
                $fatal(1,"V528 metadata/texture error model=%0d texels=%0d",mid,texels);
            if (face_valid) $fatal(1,"V528 model must not be valid before enable");
            @(negedge clk);model_ready=1;
            for(face=0;face<counts[mid];face=face+1)
            begin
                @(negedge clk);
                face_index=face[13:0];
                begin : FACE_WAIT
                    for(timeout=0;timeout<500;timeout=timeout+1)
                    begin
                        @(negedge clk);
                        if (geom_fault) $fatal(1,"V528 stream fault model=%0d face=%0d",mid,face);
                        if (face_valid) disable FACE_WAIT;
                    end
                    $fatal(1,"V528 face timeout model=%0d face=%0d",mid,face);
                end
                expected=224'd0;
                for(j=0;j<7;j=j+1)
                    expected[j*32+:32]=rom[rom[4+4*mid]+face*7+j];
                if (face_word !== expected)
                    $fatal(1,"V528 face content mismatch model=%0d face=%0d",mid,face);
                render_start=1;
                @(negedge clk);render_start=0;
            end
            @(negedge clk);
            if (geom_reads-old_geom != counts[mid]*7)
                $fatal(1,"V528 requests model=%0d got=%0d expected=%0d",mid,geom_reads-old_geom,counts[mid]*7);
            $display("PASS_MODEL model=%0d faces=%0d geom_reads=%0d texture_words=4096",mid,counts[mid],geom_reads-old_geom);
            model_ready=0;
            repeat(8) @(negedge clk);
            if (face_valid) $fatal(1,"V528 old geometry stayed valid");
        end
    endtask
    initial
    begin
        model=0;texels=0;
        repeat(6) @(negedge clk);rst_n=1;
        for(model=0;model<25;model=model+1)
        begin
            run_model(model);
            // DMA texel count reset between models without resetting the arbiter.
            @(negedge clk);
            // texels is managed by TB, not DUT; set during idle.
            texels=0;
        end
        if(geom_reads!=90590*7 || dma_reads!=25*4100 || ram.write_commands!=0 || ram.read_commands>=geom_reads+dma_reads || ram.read_advances!=3*ram.read_commands || ram.read_commands==0)
            $fatal(1,"FAIL_ASSETS command counts");
        $display("METRIC_ASSETS logical=%0d physical=%0d advances=%0d",geom_reads+dma_reads,ram.read_commands,ram.read_advances);
        $display("PASS_PHY_ASSETS models=25 faces=90590 textures=102400 words_exact=OK");
        $stop;
    end
    initial begin #1000000000; $fatal(1,"FAIL_ASSETS watchdog"); end
endmodule
