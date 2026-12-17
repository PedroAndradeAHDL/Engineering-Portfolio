`timescale 1ns/1ps
// Complete framebuffer system with actual CDC FIFOs, VGA timing, arbiter,
// FENCE and physical SSRAM pins. Two full frames, masked pixels and concurrent
// asset reads during the second frame. Uses the exact V532 background colour.
module PHY_Framebuffer_TB;
    reg clk_gpu=0,clk_mem=0,clk_vga=0,rst=0;
    always #10.000 clk_gpu=~clk_gpu;
    always #4.545 clk_mem=~clk_mem;
    always #12.5 clk_vga=~clk_vga;
    reg clear_start=0,wr_en=0,frame_complete=0;
    reg [16:0] wr_addr=0;
    reg [127:0] wr_data=0;
    reg [15:0] wr_mask=0;
    wire clear_busy,clear_done,ready,swapped;
    wire hs,vs,active,underflow,fault;
    wire [7:0] rgb;
    wire [10:0] px;
    wire [9:0] py;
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
    reg d_valid=0;
    reg [19:0] d_addr=0;
    wire d_ready,d_rsp;
    wire [31:0] d_data;
    integer clear_cmds=0, swaps=0, frames=0, checked_pixels=0, completed_frames=0;
    reg [1:0] checked_bank=0;
    integer i, n, base, start_cycle, gpu_cycles=0;
    integer asset_reads=0;
    reg [31:0] exp_word;
    wire rst_g, rst_m, rst_v;
    Reset_Synchronizer rg(.clk(clk_gpu),.rst_n_async(rst),.rst_n(rst_g));
    Reset_Synchronizer rm(.clk(clk_mem),.rst_n_async(rst),.rst_n(rst_m));
    Reset_Synchronizer rv(.clk(clk_vga),.rst_n_async(rst),.rst_n(rst_v));
    integer markers_written=0, markers_read=0, flushes=0;
    always @(posedge clk_mem)
        if(rst_m && dut.send_marker && dut.video_wr_ready)
            begin
                if(dut.pixel_wr_valid || dut.u_engine.rsp_video)
                    $fatal(1,"FAIL_V542 marker overlaps old video response");
                markers_written=markers_written+1;
            end
    always @(posedge clk_vga)
        if(rst_v)
            begin
                if(dut.vblank_start) flushes=flushes+1;
                if(dut.pixel_rd_valid && dut.pixel_rd_ready && dut.video_rd_marker)
                    begin
                        if(!dut.video_flush_request) $fatal(1,"FAIL_V542 unexpected marker");
                        markers_read=markers_read+1;
                        if(markers_read>markers_written) $fatal(1,"FAIL_V542 marker count");
                    end
                if(active && px==0 && py==0 && dut.front_valid && dut.video_flush_request)
                    $fatal(1,"FAIL_V542 flush missed next active frame");
            end
    SSRAM_Framebuffer_System #(.USE_BOOT_SYSTEM(1),.EXTERNAL_PHY(1),.COMMON_FIFO_RESET(1),.PIXEL_LANES(16)) dut
    (
        .clk_gpu(clk_gpu),.clk_mem(clk_mem),.clk_vga(clk_vga),
        .diag_mode(2'b00),.diag_boot_done_mem(1'b1),.diag_boot_words_copied(20'd0),
        .diag_engine_counts(),.diag_arbit_counts(),
        .rst_gpu(rst_g),.rst_mem(rst_m),.rst_vga(rst_v),.fifo_reset_n(rst),
        .fb_clear_start(clear_start),.fb_clear_busy(clear_busy),.fb_clear_done(clear_done),.fb_ready(ready),
        .fb_wr_en(wr_en),.fb_wr_addr(wr_addr),.fb_wr_data(wr_data),.fb_wr_mask(wr_mask),
        .frame_complete(frame_complete),.frame_swapped(swapped),
        .vga_hsync(hs),.vga_vsync(vs),.vga_rgb332(rgb),.vga_pixel_x(px),.vga_pixel_y(py),.vga_pixel_active(active),
        .video_underflow(underflow),.mem_fault(fault),
        .ssram_clk(),.ssram_addr(raw_addr),.ssram_dq(dummy_dq),.ssram_ce_n(raw_ce),.ssram_oe_n(raw_oe),.ssram_we_n(raw_we),
        .ssram_adsc_n(raw_adsc),.ssram_adsp_n(raw_adsp),.ssram_adv_n(raw_adv),.ssram_gw_n(raw_gw),.ssram_be_n(raw_be),
        .phy_rdata(rx_data),.phy_wdata(tx_data),.phy_drive(drive),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .asset_b_req_valid(1'b0),.asset_b_req_ready(),.asset_b_req_write(1'b0),.asset_b_req_addr(20'd0),
        .asset_b_req_wdata(32'd0),.asset_b_rsp_valid(),.asset_b_rsp_rdata(),
        .asset_d_req_valid(d_valid),.asset_d_req_ready(d_ready),.asset_d_req_addr(d_addr),
        .asset_d_rsp_valid(d_rsp),.asset_d_rsp_rdata(d_data)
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
    function [31:0] expected_word;
        input integer frame_id, word_id;
        begin
            expected_word=32'h72727272;
            if(word_id==0) expected_word=frame_id==1 ? 32'h11223344 : 32'h55667788;
            if(word_id==1) expected_word=32'h72BB72DD;
            if(word_id==3) expected_word=32'h12345678;
            if(word_id==5) expected_word=32'hCAFEBABE;
            if(word_id==9) expected_word=32'h11223344;
            if(word_id==11) expected_word=32'h55667788;
            if(word_id==7) expected_word=32'hDECAFBAD;
            if(word_id==119999) expected_word=frame_id==1 ? 32'hDEADBEEF : 32'h01234567;
        end
    endfunction
    always @(posedge clk_gpu)
    begin
        gpu_cycles<=gpu_cycles+1;
        if(rst)
        begin
            if(dut.cmd_wr_valid && dut.cmd_wr_ready && !dut.cmd_wr_data[55])
                clear_cmds<=clear_cmds+1;
            if(swapped) swaps<=swaps+1;
        end
    end
    // O scoreboard da imagem pertence a uma epoca de reset. Os contadores
    // historicos permanecem para comprovar os dois quadros antes do reset.
    always @(negedge clk_vga or negedge rst)
    begin
        if(!rst)
            frames=0;
        else if(rst_v && active)
        begin
            if(px==0 && py==0)
                frames=dut.front_valid ? (dut.u_engine.front_bank ? 1 : 2) : 0;
            if(frames==0 && !dut.front_valid && rgb !== 8'd0)
                $fatal(1,"FAIL_V542 nonblack video without front buffer");
            if(frames>0 && frames<=2)
            begin
                exp_word=expected_word(frames,py*200+(px>>2));
                if(rgb !== exp_word[8*px[1:0]+:8])
                    $fatal(1,"FAIL_FB pixel frame=%0d x=%0d y=%0d got=%h expected=%h",frames,px,py,rgb,exp_word[8*px[1:0]+:8]);
                if(!checked_bank[frames-1]) checked_pixels=checked_pixels+1;
                if(px==799 && py==599 && !checked_bank[frames-1])
                    begin checked_bank[frames-1]=1;completed_frames=completed_frames+1;end
            end
        end
    end
    always @(negedge clk_mem)
        if(rst && (fault || underflow)) $fatal(1,"FAIL_FB fault=%b underflow=%b",fault,underflow);
    task pixel_write;
        input [16:0] a;
        input [127:0] d;
        input [15:0] m;
        begin
            @(negedge clk_gpu);wr_addr=a;wr_data=d;wr_mask=m;wr_en=1;
            begin : READY_WAIT
                forever begin @(posedge clk_gpu);if(ready) disable READY_WAIT;end
            end
            @(negedge clk_gpu);wr_en=0;
        end
    endtask
    task draw_frame;
        input integer f;
        integer old_clear,old_swaps,t;
        begin
            @(negedge clk_gpu);old_clear=clear_cmds;old_swaps=swaps;t=gpu_cycles;
            clear_start=1;
            @(negedge clk_gpu);clear_start=0;
            wait(clear_done);@(negedge clk_gpu);
            if(clear_cmds-old_clear!=30000) $fatal(1,"FAIL_FB clear commands=%0d",clear_cmds-old_clear);
            $display("METRIC_FB_CLEAR_ENQUEUE frame=%0d gpu_cycles=%0d",f,gpu_cycles-t);
            pixel_write(0, {32'h12345678,32'hFFFFFFFF,32'hAABBCCDD,(f==1 ? 32'h11223344 : 32'h55667788)},16'hF05F);
            // Unaligned group uses two isolated writes, never wraps a physical burst.
            pixel_write(5, {32'd0,32'hDECAFBAD,32'd0,32'hCAFEBABE},16'h0F0F);
            pixel_write(8,{32'h55667788,32'd0,32'h11223344,32'd0},16'hF0F0);
            pixel_write(119996, {(f==1 ? 32'hDEADBEEF : 32'h01234567),96'd0},16'hF000);
            // FENCE must wait until the whole clear and masked writes are complete.
            @(negedge clk_gpu);frame_complete=1;
            wait(swaps==old_swaps+1);
            @(negedge clk_gpu);frame_complete=0;
            base=f==1 ? 524288 : 0;
            for(n=0;n<120000;n=n+1)
                if(ram.mem[base+n]!==expected_word(f,n))
                    $fatal(1,"FAIL_FB physical frame=%0d word=%0d data=%h",f,n,ram.mem[base+n]);
            if(ram.mem[base+120000]!==32'h0BADB002 || ram.mem[base+131071]!==32'h0BADB002)
                $fatal(1,"FAIL_FB clear exceeded framebuffer");
        end
    endtask
    task concurrent_assets;
        integer k;
        reg [19:0] a;
        begin
            for(k=0;k<1024;k=k+1)
            begin
                @(negedge clk_mem);a=20'hA0100+k;d_addr=a;d_valid=1;
                begin : AWAIT
                    forever begin @(posedge clk_mem);if(d_ready) disable AWAIT;end
                end
                @(negedge clk_mem);d_valid=0;
                while(!d_rsp) @(negedge clk_mem);
                // Sample on a falling edge, including an immediate cache-hit response.
                if(!d_rsp || d_data!==(32'hC0FFEE00+k))
                    $fatal(1,"FAIL_FB concurrent asset addr=%h data=%h",a,d_data);
                asset_reads=asset_reads+1;
            end
        end
    endtask
    initial
    begin
        for(i=0;i<120000;i=i+1)
        begin ram.mem[i]=32'hDEADDEAD;ram.mem[524288+i]=32'hDEADDEAD;end
        ram.mem[120000]=32'h0BADB002;ram.mem[131071]=32'h0BADB002;
        ram.mem[524288+120000]=32'h0BADB002;ram.mem[524288+131071]=32'h0BADB002;
        for(i=0;i<1024;i=i+1) ram.mem[20'hA0100+i]=32'hC0FFEE00+i;
        repeat(10) @(negedge clk_gpu);rst=1;
        wait(rst_g && rst_m && rst_v);
        repeat(5) @(negedge clk_gpu);
        draw_frame(1);
        fork
            draw_frame(2);
            concurrent_assets();
        join
        wait(completed_frames==2);@(negedge clk_vga);
        if(checked_pixels!=960000 || clear_cmds!=60008 || swaps!=2 || asset_reads!=1024)
            $fatal(1,"FAIL_FB counts pixels=%0d clear=%0d swaps=%0d assets=%0d",checked_pixels,clear_cmds,swaps,asset_reads);
        if(ram.write_commands!=60010 || ram.write_advances!=180012 || ram.read_commands==0 || ram.read_advances!=3*ram.read_commands)
            $fatal(1,"FAIL_FB physical counts wr=%0d rd=%0d",ram.write_commands,ram.read_commands);
        if(markers_read<2 || markers_read!=markers_written || markers_read!=flushes)
            $fatal(1,"FAIL_V542 marker totals wr=%d rd=%d requests=%d",markers_written,markers_read,flushes);
        $display("METRIC_V542 flushes=%d markers=%d",flushes,markers_read);
        // Reset global durante flush: limpa pedido, FIFO e estado de restart.
        wait(dut.video_flush_request);#1;rst=0;#1;
        if(dut.video_flush_request || dut.pixel_rd_valid || dut.marker_sent)
            $fatal(1,"FAIL_V542 reset during flush");
        repeat(8) @(negedge clk_gpu);rst=1;
        wait(rst_g && rst_m && rst_v);
        repeat(10) @(negedge clk_vga);
        if(dut.pixel_rd_valid || dut.video_flush_request || dut.front_valid || fault || underflow ||
           rgb !== 8'd0 || frames != 0)
            $fatal(1,"FAIL_V542 stale video after global reset");
        if(checked_pixels!=960000 || completed_frames!=2 || checked_bank!=2'b11)
            $fatal(1,"FAIL_V542 historical pixel coverage after reset");
        $display("METRIC_V542 reset_during_flush=OK");
        $display("METRIC_V560 native_16_lane framebuffer=OK");
        $display("PASS_PHY_FRAMEBUFFER frames=2 pixels=960000 clear_words=240000");
        $stop;
    end
    initial begin #150000000; $fatal(1,"FAIL_FB watchdog"); end
endmodule
