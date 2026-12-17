`timescale 1ns/1ps
module Adaptive_Raster_TB;
    localparam L=16;
    localparam W=20+L+80*L+17;
    reg clk=0,rst=0,start=0;
    always #8.333 clk=~clk;
    reg signed [66:0] area,fa,fb,fc,dxa,dxb,dxc,dya,dyb,dyc;
    reg signed [31:0] xmin,xmax,ymin,ymax;
    reg [2:0] tl;
    wire [1:0] busy,done,gv,re,we,fault;
    wire [9:0] px[0:1],py[0:1];
    wire [L-1:0] mask[0:1];
    wire [32*L-1:0] u[0:1],v[0:1];
    wire [16*L-1:0] z[0:1];
    wire [16:0] wa[0:1];
    wire [1:0] gr, zr;
    integer ticks=0;
    assign zr[0]=1;
    assign zr[1]=(ticks%13>=3);
    assign gr[0]=(ticks%7!=0);
    assign gr[1]=(ticks%11>=3);
    reg [W-1:0] log0[0:29999],log1[0:29999];
    integer n0=0,n1=0,reads0=0,reads1=0,jumps=0,ends=0;
    reg [1:0] saw_done=0;
    genvar g;
    generate for(g=0;g<2;g=g+1)
    begin : Gen_Case
        reg rd_rsp=0;
        always @(posedge clk) rd_rsp<=rst && re[g] && zr[g];
        Raster_Pipeline #(.LANES(L),.OPT_TRAVERSAL(g),.PIPE_Z_READ(g)) dut
        (
            .clk(clk),.rst(rst),.start(start),.tri_valid(1'b1),.area_q32(area),
            .z0(16'd160),.z1(16'd1300),.z2(16'd423),
            .u0(-32'sd12345),.u1(32'sd75123),.u2(32'sd54321),
            .v0(32'sd43212),.v1(-32'sd44123),.v2(32'sd123456),
            .F_start_AB(fa),.F_start_BC(fb),.F_start_CA(fc),
            .step_x_AB(dxa),.step_x_BC(dxb),.step_x_CA(dxc),
            .step_y_AB(dya),.step_y_BC(dyb),.step_y_CA(dyc),
            .bbox_min_x(xmin),.bbox_max_x(xmax),.bbox_min_y(ymin),.bbox_max_y(ymax),
            .start_corner_x(xmin),.start_corner_y(ymin),
            .is_top_left_AB(tl[0]),.is_top_left_BC(tl[1]),.is_top_left_CA(tl[2]),
            .pixel_x(px[g]),.pixel_y(py[g]),.pixel_mask(mask[g]),.pixel_u(u[g]),.pixel_v(v[g]),
            .group_valid(gv[g]),.group_ready(gr[g]),.busy(busy[g]),.done(done[g]),
            .profile_attr_wait(),.profile_group_launch(),.profile_coverage(),
            .z_ready(1'b1),.z_rd_en(re[g]),.z_rd_ready(zr[g]),.z_rd_addr(),
            .z_rd_rsp_valid(rd_rsp),.z_rd_data({L{16'd511}}),.z_rd_error(1'b0),
            .z_wr_en(we[g]),.z_wr_ready(1'b1),.z_wr_addr(wa[g]),.z_wr_data(z[g]),.z_wr_mask(),
            .z_wr_rsp_valid(1'b0),.z_wr_error(1'b0),.z_fault(fault[g]),
            .prep_start(1'b0),.prep_valid(1'b0),.prep_area(67'd0),.prep_f_bc(67'd0),.prep_f_ca(67'd0),
            .prep_dx_bc(67'd0),.prep_dx_ca(67'd0),.prep_dy_bc(67'd0),.prep_dy_ca(67'd0),
            .prep_align(4'd0),.prep_done(),.prep_error()
        );
    end endgenerate
    always @(posedge clk)
    begin
        ticks<=ticks+1;
        if(rst)
        begin
            if(|fault) $fatal(1,"FAIL_ADAPT depth fault");
            if(re[0] && zr[0]) reads0=reads0+1;
            if(re[1] && zr[1]) reads1=reads1+1;
            if(gv[0] && gr[0] && |mask[0])
            begin log0[n0]={px[0],py[0],mask[0],u[0],v[0],z[0],wa[0]};n0=n0+1;end
            if(gv[1] && gr[1] && |mask[1])
            begin log1[n1]={px[1],py[1],mask[1],u[1],v[1],z[1],wa[1]};n1=n1+1;end
            if(Gen_Case[1].dut.walk_step && Gen_Case[1].dut.jump_four) jumps=jumps+1;
            if(Gen_Case[1].dut.walk_step && Gen_Case[1].dut.end_empty && !Gen_Case[1].dut.bbox_next_row) ends=ends+1;
            if(re[1] && zr[1] && !(|Gen_Case[1].dut.dda_mask)) $fatal(1,"FAIL_ADAPT empty read");
            saw_done<=saw_done | done;
        end
        else saw_done<=0;
    end
    function integer min3;
        input integer a,b,c;
        begin min3=(a<b)?((a<c)?a:c):((b<c)?b:c);end
    endfunction
    function integer max3;
        input integer a,b,c;
        begin max3=(a>b)?((a>c)?a:c):((b>c)?b:c);end
    endfunction
    task draw;
        input integer ax,ay,bx,by,cx,cy;
        integer xx,yy,i;
        begin
            @(negedge clk);rst=0;repeat(3) @(negedge clk);
            n0=0;n1=0;
            xx=min3(ax,bx,cx);yy=min3(ay,by,cy);
            if(xx<0)xx=0;if(yy<0)yy=0;
            xmin=xx*65536;ymin=yy*65536;
            xmax=(max3(ax,bx,cx)>799?799:max3(ax,bx,cx))*65536;
            ymax=(max3(ay,by,cy)>599?599:max3(ay,by,cy))*65536;
            dxa=by-ay;dxb=cy-by;dxc=ay-cy;
            dya=ax-bx;dyb=bx-cx;dyc=cx-ax;
            fa=dxa*(xx-ax)+dya*(yy-ay);
            fb=dxb*(xx-bx)+dyb*(yy-by);
            fc=dxc*(xx-cx)+dyc*(yy-cy);
            area=dxb*(ax-bx)+dyb*(ay-by);
            if(area>=0) $fatal(1,"FAIL_ADAPT invalid test winding");
            tl={dxc<0 || (dxc==0 && dyc>0),dxb<0 || (dxb==0 && dyb>0),dxa<0 || (dxa==0 && dya>0)};
            rst=1;repeat(3) @(negedge clk);start=1;@(negedge clk);start=0;
            wait(&saw_done);@(negedge clk);
            if(n0!=n1 || n0==0) $fatal(1,"FAIL_ADAPT groups %0d %0d",n0,n1);
            for(i=0;i<n0;i=i+1)
                if(log0[i]!==log1[i]) $fatal(1,"FAIL_ADAPT output mismatch index=%0d",i);
        end
    endtask
    integer ci;
    reg signed [66:0] ce,co,cs;
    reg ct;
    initial
    begin
        // Exact modular sign/zero checks, including overflow and top-left boundaries.
        for(ci=0;ci<4096;ci=ci+1)
        begin
            ce={$random,$random,$random};co={$random,$random,$random};ct=ci%2;
            if(ci%8==0) ce=-co;
            if(ci%8==1) ce=-co+67'sh40000000000000000;
            cs=ce+co;
            if(Gen_Case[1].dut.inside_shifted(ce,-co,ct)!==(cs<0 || (cs==0 && ct)))
                $fatal(1,"FAIL_ADAPT modular coverage");
        end
        draw(190,3,193,60,0,60); // leading empty regions, long jumps
        draw(5,2,205,2,5,63);   // trailing empty regions, horizontal edge
        draw(-11,5,92,4,83,51); // clipped, nonaligned start
        draw(37,7,42,8,39,18); // small triangle, no setup overhead
        draw(700,570,820,571,791,610); // right/bottom clipping
        if(jumps==0 || ends==0 || reads1>=reads0) $fatal(1,"FAIL_ADAPT no real reduction");
        $display("PASS_ADAPTIVE_RASTER exact_groups jump4 early_row stalls clipped");
        $display("JUMPS=%0d EARLY_ROWS=%0d Z_READS_REF=%0d Z_READS_OPT=%0d",jumps,ends,reads0,reads1);
        $stop;
    end
    initial begin #10000000;$fatal(1,"FAIL_ADAPT watchdog");end
endmodule
