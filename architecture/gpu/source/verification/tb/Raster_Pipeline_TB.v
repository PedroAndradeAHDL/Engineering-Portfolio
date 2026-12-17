`timescale 1ns/1ps
// Independent pixel oracle; 4 and 8 lanes execute the same triangles.
// Checks full group order, exact affine signed UV, Z9 equality/overlap,
// texture clamping, byte masks, two-clock FIFO/serializer and FENCE order.
module Raster_Pipeline_Case #(parameter LANES=8)(output reg finished);
    reg clk=0,memclk=0,rst=0;
    always #8.333 clk=~clk;
    always #4.545 memclk=~memclk;
    reg start=0,tri_valid=1,clear=0;
    reg [15:0] z0=160,z1=320,z2=480;
    reg [16:0] light=17'h10000;
    localparam signed [31:0] U0=-8192,U1=73728,U2=32768,V0=0,V1=131072,V2=-4096;
    wire [9:0] x,y;
    wire [LANES-1:0] mask,zm,ten,fm;
    wire [32*LANES-1:0] u,v;
    wire [16*LANES-1:0] zd,zw;
    wire [16:0] ra,wa,fa;
    wire gv,gr,rb,done,zready,zcb,zcd,re,rr,rv,rerr,we,wr,wv,werr,zfault;
    wire [14*LANES-1:0] ta;
    wire [8*LANES-1:0] td,fd;
    wire fe,fr,sbusy;
    reg tw=0;
    reg [11:0] twa=0;
    reg [31:0] twd=0;
    reg fence=0;
    localparam CW=(LANES==16)?164:((LANES==8)?93:56);
    wire [CW-1:0] cwdata,crdata;
    wire cwv,cwr,crv,crr,ov,ordy;
    wire [55:0] od;
    reg [15:0] cycle=0;
    reg stress=0,force_block=0;
    // Long deterministic backpressure forces a full tiny asynchronous FIFO.
    assign ordy=rst && !force_block && (!stress || (cycle[7:0]>=8'd220));
    always @(posedge memclk or negedge rst)
    begin if(!rst) cycle<=0;else cycle<=cycle+1'b1;end
    Raster_Pipeline #(.LANES(LANES),.PIPE_Z_READ(1)) r
    (
        .clk(clk),.rst(rst),.start(start),.tri_valid(tri_valid),.area_q32(-67'sd192),
        .z0(z0),.z1(z1),.z2(z2),.u0(U0),.u1(U1),.u2(U2),.v0(V0),.v1(V1),.v2(V2),
        .F_start_AB(67'sd0),.F_start_BC(-67'sd192),.F_start_CA(67'sd0),
        .step_x_AB(67'sd0),.step_y_AB(-67'sd24),.step_x_BC(67'sd8),.step_y_BC(67'sd24),
        .step_x_CA(-67'sd8),.step_y_CA(67'sd0),
        .bbox_min_x(32'sd196608),.bbox_max_x(32'sd1769472),.bbox_min_y(32'sd131072),.bbox_max_y(32'sd655360),
        .start_corner_x(32'sd196608),.start_corner_y(32'sd131072),
        .is_top_left_AB(1'b0),.is_top_left_BC(1'b1),.is_top_left_CA(1'b0),
        .pixel_x(x),.pixel_y(y),.pixel_mask(mask),.pixel_u(u),.pixel_v(v),.group_valid(gv),.group_ready(gr),.busy(rb),.done(done),
        .z_ready(zready),.z_rd_en(re),.z_rd_ready(rr),.z_rd_addr(ra),.z_rd_rsp_valid(rv),.z_rd_data(zd),.z_rd_error(rerr),
        .z_wr_en(we),.z_wr_ready(wr),.z_wr_addr(wa),.z_wr_data(zw),.z_wr_mask(zm),.z_wr_rsp_valid(wv),.z_wr_error(werr),.z_fault(zfault),
        .prep_start(1'b0),.prep_valid(1'b0),.prep_area(67'd0),.prep_f_bc(67'd0),.prep_f_ca(67'd0),
        .prep_dx_bc(67'd0),.prep_dx_ca(67'd0),.prep_dy_bc(67'd0),.prep_dy_ca(67'd0),
        .prep_align({$clog2(LANES){1'b0}}),.prep_done(),.prep_error()
    );
    Z_Buffer_Banked #(.LANES(LANES)) z
    (
        .clk(clk),.rst(rst),.clear_start(clear),.clear_busy(zcb),.clear_done(zcd),.ready(zready),
        .rd_req(re),.rd_ready(rr),.rd_addr(ra),.rd_rsp_valid(rv),.rd_data(zd),.rd_error(rerr),
        .wr_req(we),.wr_ready(wr),.wr_addr(wa),.wr_data(zw),.wr_mask(zm),.wr_rsp_valid(wv),.wr_error(werr)
    );
    Pixel_Shader_Pipeline #(.LANES(LANES)) ps
    (
        .clk(clk),.rst(rst),.group_valid(gv),.group_ready(gr),.pixel_x(x),.pixel_y(y),.pixel_mask(mask),.pixel_u(u),.pixel_v(v),.light_intensity(light),
        .tex_rd_en(ten),.tex_rd_addr(ta),.tex_rd_data(td),.fb_wr_en(fe),.fb_wr_ready(fr),.fb_wr_addr(fa),.fb_wr_data(fd),.fb_wr_mask(fm),.busy(sbusy)
    );
    Texture_Cache #(.LANES(LANES)) tex(.clk(clk),.rd_en(ten),.rd_addr(ta),.rd_data(td),.wr_en(tw),.wr_addr(twa),.wr_data(twd));
    Framebuffer_Write_Port #(.PIXEL_LANES(LANES),.BURST_CLEAR(1)) port
    (
        .clk(clk),.rst(rst),.clear_start(1'b0),.clear_busy(),.clear_done(),.ready(fr),
        .wr_en(fe),.wr_addr(fa),.wr_data(fd),.wr_mask(fm),.frame_complete(fence),.swap_ack_toggle_async(1'b0),.swap_ack_pulse(),
        .fifo_wr_valid(cwv),.fifo_wr_ready(cwr),.fifo_wr_data(cwdata),.back_bank()
    );
    Async_FIFO #(.WIDTH(CW),.AW(LANES==16 ? 2 : 3)) fifo(.wr_clk(clk),.rd_clk(memclk),.rst_n(rst),.wr_valid(cwv),.wr_ready(cwr),.wr_data(cwdata),.rd_valid(crv),.rd_ready(crr),.rd_data(crdata));
    Framebuffer_Command_Serializer #(.PIXEL_LANES(LANES)) ser(.clk(memclk),.rst(rst),.in_valid(crv),.in_ready(crr),.in_data(crdata),.out_valid(ov),.out_ready(ordy),.out_data(od));
    function [7:0] texel;
        input integer address;
        begin texel=address[7:0]^address[13:6]^8'hA5;end
    endfunction
    function integer clamp_uv;
        input integer val;
        begin if(val<=0) clamp_uv=0;else if(val>=65536) clamp_uv=127;else clamp_uv=val/512;end
    endfunction
    function [7:0] shade;
        input [7:0] c;
        input integer l;
        integer a,b,d;
        begin
            a=(c[7:5]*l+32768)/65536;b=(c[4:2]*l+32768)/65536;d=(c[1:0]*l+32768)/65536;
            shade={a[2:0],b[2:0],d[1:0]};
        end
    endfunction
    reg [55:0] expected[0:4095];
    integer ex_count=0,received=0;
    integer refz[0:511];
    integer exp_groups=0,groups=0,overlap=0,consecutive=0,max_consecutive=0,stalls=0;
    reg held=0;
    reg [17+9*LANES-1:0] held_out;
    // No scoreboard is weakened by checking the serializer's own input: the
    // expected writes are generated independently from triangle math.
    always @(posedge memclk)
        if(rst && ov && ordy)
        begin
            if(received>=ex_count || od!==expected[received])
                $fatal(1,"FAIL_V560 lane=%0d command=%0d got=%h exp=%h",LANES,received,od,expected[received]);
            received=received+1;
        end
    always @(posedge clk)
        if(rst)
        begin
            if(zfault || (we && !wr)) $fatal(1,"FAIL_V560 depth collision lanes=%0d",LANES);
            if(gv && gr) groups=groups+1;
            if(re && rr)
            begin
                consecutive=consecutive+1;
                if(consecutive>max_consecutive) max_consecutive=consecutive;
                if(we) overlap=overlap+1;
            end
            else consecutive=0;
            if(held && (!fe || {fa,fd,fm}!==held_out)) $fatal(1,"FAIL_V560 unstable output under stall lanes=%0d",LANES);
            held=fe && !fr;
            if(held) begin held_out={fa,fd,fm};stalls=stalls+1;end
        end
        else held=0;
    task oracle;
        input integer az,bz,cz,l;
        integer yy,base,xx,j,a,b,zz,uq,vq,idx,qz;
        reg signed [63:0] t;
        reg [31:0] wdata;
        reg [3:0] wmask;
        reg [16:0] addr;
        begin
            // The same ordered 32-bit words are expected for either lane count.
            for(yy=2;yy<=10;yy=yy+1)
                for(base=0;base<=24;base=base+4)
                begin
                    wdata=0;wmask=0;
                    for(j=0;j<4;j=j+1)
                    begin
                        xx=base+j;
                        if(xx>3 && yy>2 && 8*(xx-3)+24*(yy-2)<=192)
                        begin
                            a=((192-8*(xx-3)-24*(yy-2))*65536)/192;
                            b=(8*(xx-3)*65536)/192;
                            t=64'sd65536*cz+64'sd1*a*(az-cz)+64'sd1*b*(bz-cz);zz=t>>>16;
                            qz=zz>=8160?510:zz>>4;
                            idx=yy*32+xx;
                            if(qz<refz[idx])
                            begin
                                refz[idx]=qz;
                                t=64'sd65536*U2+64'sd1*a*(U0-U2)+64'sd1*b*(U1-U2);uq=t>>>16;
                                t=64'sd65536*V2+64'sd1*a*(V0-V2)+64'sd1*b*(V1-V2);vq=t>>>16;
                                wdata[8*j+:8]=shade(texel(clamp_uv(vq)*128+clamp_uv(uq)),l);
                                wmask[j]=1;
                            end
                        end
                    end
                    if(|wmask)
                    begin
                        addr=yy*200+base/4;
                        expected[ex_count]={1'b0,1'b1,addr,wdata,wmask,1'b0};ex_count=ex_count+1;
                    end
                end
            exp_groups=exp_groups+9*(27/LANES+1);
        end
    endtask
    task draw;
        input integer az,bz,cz,l;
        begin
            @(negedge clk);z0=az;z1=bz;z2=cz;light=l;
            oracle(az,bz,cz,l);
            start=1;@(negedge clk);start=0;
            wait(done);@(negedge clk);wait(!sbusy);@(negedge clk);
        end
    endtask
    integer k;
    initial
    begin
        finished=0;
        for(k=0;k<512;k=k+1) refz[k]=511;
        repeat(5) @(negedge clk);rst=1;
        for(k=0;k<4096;k=k+1)
        begin
            @(negedge clk);tw=1;twa=k;twd={texel(k*4+3),texel(k*4+2),texel(k*4+1),texel(k*4)};
        end
        @(negedge clk);tw=0;clear=1;
        @(negedge clk);clear=0;wait(zcd);@(negedge clk);
        draw(160,320,480,65536);
        // Equal Z9 must not overwrite even with different light.
        draw(160,320,480,32768);
        stress=1;
        if(LANES==16)
        begin
            // Guarantee FIFO backpressure in the smaller 16-lane case.
            force_block=1;
            fork
                begin repeat(2048) @(negedge memclk);force_block=0;end
                begin draw(80,240,400,32768);end
            join
        end
        else draw(80,240,400,32768);
        draw(640,64,640,49152);
        @(negedge clk);tri_valid=0;start=1;
        @(negedge clk);start=0;
        if(rb) $fatal(1,"FAIL_V560 invalid packet busy");
        @(negedge clk);tri_valid=1;
        expected[ex_count]={1'b1,1'b1,17'd0,32'd0,4'd0,1'b0};ex_count=ex_count+1;
        fence=1;
        wait(received==ex_count);@(negedge clk);fence=0;
        repeat(10) @(negedge clk);
        if(groups!=exp_groups || max_consecutive<3 || overlap==0 || stalls==0 || zfault)
            $fatal(1,"FAIL_V560 counts lanes=%0d groups=%0d exp=%0d IIrun=%0d overlap=%0d stalls=%0d",LANES,groups,exp_groups,max_consecutive,overlap,stalls);
        $display("METRIC_V560 lanes=%0d writes=%0d groups=%0d max_consecutive=%0d overlap=%0d stalls=%0d",LANES,received-1,groups,max_consecutive,overlap,stalls);
        // Reset a live pipeline with pending work (no commands consumed).
        @(negedge clk);stress=1;start=1;
        @(negedge clk);start=0;
        wait(r.s1_valid);#1;rst=0;
        repeat(4) @(negedge clk);
        if(gv || rb || sbusy || ov || fe || zfault) $fatal(1,"FAIL_V560 reset drain lanes=%0d",LANES);
        finished=1;
    end
endmodule
module Raster_Pipeline_TB;
    wire done4,done8,done16;
    Raster_Pipeline_Case #(.LANES(4)) c4(done4);
    Raster_Pipeline_Case #(.LANES(8)) c8(done8);
    Raster_Pipeline_Case #(.LANES(16)) c16(done16);
    initial begin wait(done4&&done8&&done16);$display("PASS_RASTER_PIPELINE lanes4and8and16 exact_pixels depth stalls fence reset");$stop;end
    initial begin #20000000;$fatal(1,"FAIL_V560 watchdog");end
endmodule
