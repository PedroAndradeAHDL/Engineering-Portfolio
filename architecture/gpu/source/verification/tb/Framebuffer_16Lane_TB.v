`timescale 1ns/1ps
module Framebuffer_16Lane_TB;
    reg clk=0,mclk=0,rst=0;
    always #8.333 clk=~clk;
    always #4.545 mclk=~mclk;
    reg clear=0,wr_en=0,fence=0,ack=0,consume=1;
    reg [16:0] addr=0;
    reg [127:0] data=0;
    reg [15:0] mask=0;
    wire busy,clear_done,ready,ack_pulse,bank;
    wire wv,wr,rv,rr,ov;
    wire [163:0] wd,rd;
    wire [55:0] od;
    wire native;
    wire [107:0] extra;
    wire [164:0] observed={native,(native ? extra : 108'd0),od};
    reg [15:0] lfsr=16'hace1;
    wire out_ready=consume && (lfsr[2:0]!=0);
    always @(posedge mclk or negedge rst)
    begin
        if(!rst) lfsr<=16'hace1;
        else lfsr<={lfsr[14:0],lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
    end
    Framebuffer_Write_Port #(.WORDS(13),.BURST_CLEAR(1),.PIXEL_LANES(16)) u_port
    (.clk(clk),.rst(rst),.clear_start(clear),.clear_busy(busy),.clear_done(clear_done),.ready(ready),
     .wr_en(wr_en),.wr_addr(addr),.wr_data(data),.wr_mask(mask),.frame_complete(fence),
     .swap_ack_toggle_async(ack),.swap_ack_pulse(ack_pulse),.fifo_wr_valid(wv),.fifo_wr_ready(wr),.fifo_wr_data(wd),.back_bank(bank));
    Async_FIFO #(.WIDTH(164),.AW(3)) u_fifo
    (.wr_clk(clk),.rd_clk(mclk),.rst_n(rst),.wr_valid(wv),.wr_ready(wr),.wr_data(wd),.rd_valid(rv),.rd_ready(rr),.rd_data(rd));
    Framebuffer_Command_Serializer #(.PIXEL_LANES(16),.NATIVE_BURST(1)) u_ser
    (.clk(mclk),.rst(rst),.in_valid(rv),.in_ready(rr),.in_data(rd),.out_valid(ov),.out_ready(out_ready),.out_data(od),.out_native(native),.out_extra(extra));
    reg [164:0] expected[0:270000];
    integer sent=0,got=0,stalls=0,full_cycles=0,simultaneous=0;
    reg held=0;
    reg [164:0] held_data;
    always @(posedge mclk)
    begin
        if(!rst) held=0;
        else
        begin
            if(u_ser.Gen_Input_Buffer.count>2 || rr!==(u_ser.Gen_Input_Buffer.count!=2))
                $fatal(1,"FAIL_FB16 registered credit");
            if(u_ser.Gen_Input_Buffer.count==2) full_cycles=full_cycles+1;
            if(u_ser.Gen_Input_Buffer.push && u_ser.Gen_Input_Buffer.pop) simultaneous=simultaneous+1;
            if(held && (!ov || observed!==held_data)) $fatal(1,"FAIL_FB16 stalled command changed");
            held=ov && !out_ready;
            if(held) begin held_data=observed;stalls=stalls+1;end
            if(ov && out_ready)
            begin
                if(got>=sent || observed!==expected[got]) $fatal(1,"FAIL_FB16 cmd=%0d got=%h exp=%h",got,observed,expected[got]);
                got=got+1;
            end
        end
    end
    task expect_cmd;
        input [55:0] cmd;
        begin expected[sent]=cmd;sent=sent+1;end
    endtask
    task push;
        input [16:0] base;
        input [15:0] m;
        input [127:0] d;
        integer n,words_present;
        reg [16:0] word_addr;
        begin
            @(negedge clk);
            words_present=0;
            for(n=0;n<4;n=n+1) if(|m[4*n+:4]) words_present=words_present+1;
            if(base[1:0]==0 && base<=119996 && words_present>=2)
            begin
                expected[sent]={1'b1,d[127:96],m[15:12],d[95:64],m[11:8],d[63:32],m[7:4],
                                1'b0,bank,base,d[31:0],m[3:0],1'b1};
                sent=sent+1;
            end
            else for(n=0;n<4;n=n+1)
                if(|m[4*n+:4])
                begin
                    word_addr=base+n;
                    expect_cmd({1'b0,bank,word_addr,d[32*n+:32],m[4*n+:4],1'b0});
                end
            addr=base;mask=m;data=d;wr_en=1;
            @(posedge clk);
            while(!ready) @(posedge clk);
            @(negedge clk);wr_en=0;
        end
    endtask
    task wait_drain;
        begin wait(got==sent);repeat(12) @(negedge mclk);if(rv || ov || u_ser.head_valid) $fatal(1,"FAIL_FB16 not drained");end
    endtask
    integer i;
    reg [31:0] pattern;
    initial
    begin
        repeat(6) @(negedge clk);rst=1;
        wait(ready);
        // Clear 13 words: 3 burst commands followed by one single word.
        for(i=0;i<12;i=i+4) expect_cmd({1'b0,1'b1,i[16:0],32'h72727272,4'hf,1'b1});
        expect_cmd({1'b0,1'b1,17'd12,32'h72727272,4'hf,1'b0});
        @(negedge clk);clear=1;
        @(negedge clk);clear=0;wait(clear_done);wait_drain;
        // Force both registered slots full while downstream is stalled.
        @(negedge mclk);consume=0;
        push(17'd0,16'hffff,128'h00112233_44556677_8899aabb_ccddeeff);
        push(17'd4,16'hf0f0,128'hffeeddcc_bbaa9988_77665544_33221100);
        push(17'd8,16'h1111,128'hfedcba98_76543210_01234567_89abcdef);
        wait(u_ser.Gen_Input_Buffer.count==2);
        repeat(8) @(negedge mclk);
        if(rr || !ov || got>=sent) $fatal(1,"FAIL_FB16 full buffer not held");
        consume=1;wait_drain;
        // All possible 16-bit byte masks. Distinct payload for each word.
        for(i=0;i<65536;i=i+1)
        begin
            pattern=32'h10203040 ^ i;
            push((i%30000)*4,i[15:0],{pattern^32'hf0f0f0f0,pattern^32'h33333333,pattern^32'hcccccccc,pattern});
        end
        @(negedge clk);expect_cmd({1'b1,1'b1,17'd0,32'd0,4'd0,1'b0});fence=1;
        wait_drain;
        @(negedge clk);ack=1;wait(ack_pulse);
        @(negedge clk);fence=0;
        if(bank!==1'b0) $fatal(1,"FAIL_FB16 bank swap");
        push(17'd119996,16'hf00f,128'h0123456789abcdef_fedcba9876543210);
        push(17'd5,16'hffff,128'h0123456789abcdef_fedcba9876543210);
        push(17'd119998,16'h00ff,128'h0123456789abcdef_fedcba9876543210);
        wait_drain;
        if(stalls==0 || full_cycles==0 || simultaneous==0) $fatal(1,"FAIL_FB16 no backpressure tested");
        // Reset when a multiword command is pending at FIFO head.
        @(negedge mclk);consume=0;
        push(17'd9,16'hffff,128'h11_22_33_44);
        push(17'd12,16'hffff,128'h55667788);
        wait(u_ser.Gen_Input_Buffer.count==2);
        @(negedge mclk);consume=1;
        @(posedge mclk);while(!(ov&&out_ready)) @(posedge mclk);
        @(negedge mclk);consume=0;#1;rst=0;ack=0;
        repeat(6) @(negedge clk);
        sent=0;got=0;rst=1;consume=1;wait(ready);
        push(17'd0,16'h8000,128'h44332211_88776655_ccbbaa99_ffeeddcc);
        wait_drain;
        $display("BUFFER_FULL_CYCLES=%0d SIMULTANEOUS_PUSH_POP=%0d",full_cycles,simultaneous);
        $display("PASS_FB16 all_65536_masks clear fence swap stalls reset elastic_buffer");$stop;
    end
    initial begin #20000000;$fatal(1,"FAIL_FB16 watchdog");end
endmodule
