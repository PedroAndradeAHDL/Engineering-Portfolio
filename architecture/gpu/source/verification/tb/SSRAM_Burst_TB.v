`timescale 1ns/1ps
// Real registered PHY, 110 MHz, both SRAM burst orders and unique words.
module SSRAM_Burst_Harness #(parameter integer INTERLEAVED=0)(output reg passed=0);
    reg clk=0,mclk=0,rxclk=0,rst=0;
    always #4.545 clk=~clk;
    initial begin #8.409; forever #4.545 mclk=~mclk; end
    initial begin #7.5; forever #4.545 rxclk=~rxclk; end
    reg valid=0,write_req=0,burst=0;
    reg native_req=0;
    reg [107:0] extra=0;
    reg [19:0] addr=0;
    reg [31:0] wdata=0;
    reg [3:0] mask=0;
    wire ready,rsp;
    wire [31:0] rdata,phy_rx,phy_tx,dummy,dq;
    wire drive,roe,rwe,radsc,radsp,radv,rgw,oe,we,adsc,adsp,adv,gw;
    wire [18:0] raw_addr;
    wire [26:1] pad_addr;
    wire [1:0] rce,ce;
    wire [3:0] rbe,be;
    integer i,j,rd0,wr0,ra0,wa0;
    integer accepts=0,replies=0,aborts=0;
    SSRAM_Controller #(.EXTERNAL_PHY(1),.ENABLE_BURST(1),.NATIVE_BURST(1)) dut
    (
        .clk(clk),.rst(rst),.req_native(native_req),.req_extra(extra),.req_valid(valid),.req_ready(ready),.req_write(write_req),.req_burst(burst),
        .req_addr(addr),.req_wdata(wdata),.req_byte_en(mask),.rsp_valid(rsp),.rsp_rdata(rdata),
        .ssram_clk(),.ssram_addr(raw_addr),.ssram_dq(dummy),.ssram_ce_n(rce),.ssram_oe_n(roe),.ssram_we_n(rwe),
        .ssram_adsc_n(radsc),.ssram_adsp_n(radsp),.ssram_adv_n(radv),.ssram_gw_n(rgw),.ssram_be_n(rbe),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .phy_rdata(phy_rx),.phy_wdata(phy_tx),.phy_drive(drive)
    );
    Shared_Memory_PHY #(.INDEPENDENT_RX(1)) phy
    (
        .clk(clk),.rx_clk(rxclk),.rst_n(rst),.s_addr(raw_addr),.s_ce_n(rce),.s_be_n(rbe),.s_oe_n(roe),.s_we_n(rwe),
        .s_adsc_n(radsc),.s_adsp_n(radsp),.s_adv_n(radv),.s_gw_n(rgw),.s_wdata(phy_tx),.s_drive(drive),.rdata(phy_rx),
        .f_addr(22'd0),.f_ce_n(1'b1),.f_oe_n(1'b1),.f_rst_n(1'b1),.overlap(),.FS_ADDR(pad_addr),.FS_DQ(dq),
        .SSRAM_BE(be),.SSRAM0_CE_N(ce[0]),.SSRAM1_CE_N(ce[1]),.SSRAM_OE_N(oe),.SSRAM_WE_N(we),
        .SSRAM_ADSC_N(adsc),.SSRAM_ADSP_N(adsp),.SSRAM_ADV_N(adv),.SSRAM_GW_N(gw),
        .FL_CE_N(),.FL_OE_N(),.FL_RST_N(),.FL_WE_N(),.FL_WP_N()
    );
    SSRAM_ISSI_Model #(.ALLOW_BURST(1),.INTERLEAVED(INTERLEAVED)) ram
    (
        .clk(mclk),.addr(pad_addr[20:2]),.dq(dq),.ce_n(ce),.oe_n(oe),.we_n(we),
        .adsc_n(adsc),.adsp_n(adsp),.adv_n(adv),.gw_n(gw),.be_n(be)
    );
    always @(posedge clk)
        if(rst)
            begin
                if(valid && ready) accepts=accepts+1;
                if(rsp) replies=replies+1;
                if(replies>accepts-aborts) $fatal(1,"FAIL_V550 spurious response");
            end
    task launch;
        input wr,br;
        input [19:0] a;
        input [31:0] d;
        input [3:0] m;
        begin
            @(negedge clk);valid=1;write_req=wr;burst=br;addr=a;wdata=d;mask=m;
            begin : ACCEPT
                forever begin @(posedge clk); if(ready) disable ACCEPT; end
            end
            @(negedge clk);valid=0;
            // The request bus is intentionally changed while response is pending.
            native_req=0;extra=0;addr=20'hFFFFF;wdata=32'hBADBAD00;mask=0;burst=0;write_req=0;
        end
    endtask
    task read_check;
        input br;
        input [19:0] a;
        input [31:0] expected;
        input integer commands,advances;
        integer a0,b0;
        begin
            a0=ram.read_commands;b0=ram.read_advances;
            launch(0,br,a,0,0);
            while(!rsp) @(negedge clk);
            if(rdata!==expected || ram.read_commands-a0!=commands || ram.read_advances-b0!=advances)
                $fatal(1,"FAIL_V550 read mode=%d addr=%h got=%h expected=%h commands=%d advances=%d",INTERLEAVED,a,rdata,expected,ram.read_commands-a0,ram.read_advances-b0);
            @(negedge clk);
        end
    endtask
    task write_check;
        input br;
        input [19:0] a;
        input [31:0] d;
        input [3:0] m;
        input integer commands,advances;
        integer a0,b0;
        begin
            a0=ram.write_commands;b0=ram.write_advances;
            launch(1,br,a,d,m);
            while(!rsp) @(negedge clk);
            if(ram.write_commands-a0!=commands || ram.write_advances-b0!=advances)
                $fatal(1,"FAIL_V550 write counts addr=%h",a);
            @(negedge clk);
        end
    endtask
    task native_check;
        input [19:0] a;
        input [127:0] d;
        input [15:0] m;
        integer k,b,c0,a0;
        reg [31:0] expected[0:3];
        begin
            for(k=0;k<4;k=k+1)
            begin
                expected[k]=ram.mem[a+k];
                for(b=0;b<4;b=b+1)
                    if(m[4*k+b]) expected[k][8*b+:8]=d[32*k+8*b+:8];
            end
            c0=ram.write_commands;a0=ram.write_advances;
            native_req=1;extra={d[127:96],m[15:12],d[95:64],m[11:8],d[63:32],m[7:4]};
            launch(1,1,a,d[31:0],m[3:0]);
            while(!rsp) @(negedge clk);
            if(ram.write_commands-c0!=1 || ram.write_advances-a0!=3)
                $fatal(1,"FAIL_NATIVE physical burst count");
            for(k=0;k<4;k=k+1)
                if(ram.mem[a+k]!==expected[k]) $fatal(1,"FAIL_NATIVE word/mask order");
            @(negedge clk);
            for(k=0;k<4;k=k+1) read_check(1,a+k,expected[k],k==0,k==0?3:0);
        end
    endtask
    function [31:0] pattern;
        input [19:0] a;
        begin pattern=32'hB3570000 ^ {a,12'h0} ^ {12'h0,a}; end
    endfunction
    initial
        begin
            // Populate different physical addresses with distinct words, not repeated fill.
            for(i=0;i<8;i=i+1)
                begin
                    ram.mem[20'h00010+i]=pattern(20'h00010+i);
                    ram.mem[20'h80010+i]=pattern(20'h80010+i);
                    ram.mem[20'h20010+i]=pattern(20'h20010+i);
                    ram.mem[20'hA0010+i]=pattern(20'hA0010+i);
                end
            for(i=0;i<4;i=i+1)
                begin
                    ram.mem[20'h7FFFC+i]=pattern(20'h7FFFC+i);
                    ram.mem[20'hFFFFC+i]=pattern(20'hFFFFC+i);
                end
            repeat(8) @(negedge clk);rst=1;
            // First access can start at arbitrary offset. Physical burst always aligned.
            read_check(1,20'h00012,pattern(20'h00012),1,3);
            read_check(1,20'h20013,pattern(20'h20013),1,3);
            for(i=0;i<4;i=i+1)
                begin
                    read_check(1,20'h00010+i,pattern(20'h00010+i),0,0);
                    read_check(1,20'h20010+i,pattern(20'h20010+i),0,0);
                end
            // Bank is part of both tags. Highest physical addresses stay in their own chip.
            read_check(1,20'h80010,pattern(20'h80010),1,3);
            read_check(1,20'hA0010,pattern(20'hA0010),1,3);
            read_check(1,20'h7FFFF,pattern(20'h7FFFF),1,3);
            read_check(1,20'hFFFFF,pattern(20'hFFFFF),1,3);
            read_check(1,20'hFFFFC,pattern(20'hFFFFC),0,0);
            // Cache invalidation must cover isolated masked writes and burst clear.
            write_check(0,20'h80011,32'h12345678,4'b0101,1,0);
            read_check(1,20'h80011,(pattern(20'h80011)&32'hFF00FF00)|32'h00340078,1,3);
            write_check(1,20'h80010,32'h72727272,4'hF,1,3);
            for(i=0;i<4;i=i+1)
                begin
                    if(ram.mem[20'h80010+i]!==32'h72727272) $fatal(1,"FAIL_V550 burst write content");
                    read_check(1,20'h80010+i,32'h72727272,i==0,i==0?3:0);
                end
            if(ram.mem[20'h80014]!==pattern(20'h80014) || ram.mem[20'h00010]!==pattern(20'h00010))
                $fatal(1,"FAIL_V550 burst write overrun or bank alias");
            // Empty mask is no-op; unsafe burst requests fall back to single word.
            write_check(1,20'h80010,32'hFFFFFFFF,0,0,0);
            read_check(1,20'h80010,32'h72727272,0,0);
            write_check(1,20'h80011,32'h89ABCDEF,4'hF,1,0);
            write_check(1,20'h80010,32'h000000AA,4'h1,1,0);
            read_check(1,20'h80010,32'h727272AA,1,3);
            read_check(1,20'h80011,32'h89ABCDEF,0,0);
            read_check(1,20'h80012,32'h72727272,0,0);
            // Boot-like isolated access must not hit/fill a cache or emit ADV.
            read_check(0,20'h80011,32'h89ABCDEF,1,0);
            write_check(0,20'h20010,32'hABCDEF01,4'hF,1,0);
            read_check(1,20'h20010,32'hABCDEF01,1,3);
            // Different data and byte mask per beat, including holes and first mask zero.
            native_check(20'h80010,128'h01234567_89abcdef_10203040_aabbccdd,16'hf05a);
            native_check(20'h80010,128'hfedcba98_76543210_99887766_55443322,16'h10f0);
            native_check(20'h00010,128'h12345678_abcdef01_abcdef02_abcdef03,16'hffff);
            native_check(20'h7FFFC,128'h01234567_89abcdef_10203040_aabbccdd,16'h5555);
            native_check(20'hFFFFC,128'h01234567_89abcdef_10203040_aabbccdd,16'hf0f0);
            // Reset while a read fill is active: no stale response/tag afterwards.
            launch(0,1,20'hA0014,0,0);
            wait(!adv); @(negedge clk);rst=0;aborts=aborts+1;
            repeat(6) @(negedge clk);rst=1;
            repeat(3) @(negedge clk);
            if(rsp) $fatal(1,"FAIL_V550 stale response after reset");
            read_check(1,20'hA0014,pattern(20'hA0014),1,3);
            read_check(1,20'h80010,ram.mem[20'h80010],1,3);
            repeat(3) @(negedge clk);
            if(accepts!=replies+aborts) $fatal(1,"FAIL_V550 response conservation");
            $display("METRIC_BURST mode=%d requests=%d responses=%d aborted=%d reads=%d advances=%d writes=%d advances=%d",INTERLEAVED,accepts,replies,aborts,ram.read_commands,ram.read_advances,ram.write_commands,ram.write_advances);
            passed=1;
        end
endmodule
module SSRAM_Burst_TB;
    wire linear_pass,interleaved_pass;
    SSRAM_Burst_Harness #(.INTERLEAVED(0)) linear(.passed(linear_pass));
    SSRAM_Burst_Harness #(.INTERLEAVED(1)) interleaved(.passed(interleaved_pass));
    initial begin wait(linear_pass && interleaved_pass); $display("PASS_BURST_CONTROLLER both_modes=OK"); $stop; end
    initial begin #1000000; $fatal(1,"FAIL_V550 controller watchdog"); end
endmodule
