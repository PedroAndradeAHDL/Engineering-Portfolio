`timescale 1ns/1ps
// Compare the actual early-divider DDA against the legacy DDA, bit for bit.
// Start the following preparation at the exact edge that ST_LOAD consumes
// the previous divider result; vary area, alignment, UV, depth and row steps.
module Attribute_Overlap_TB;
    reg clk=0,rst=0;
    always #10 clk=~clk;
    reg init=0,init_valid=1,prep=0,prep_valid=1,launch=0,row_step=0,last_row=0;
    reg [15:0] mask=16'hffff;
    reg jump=0,wide=0;
    integer build_cycles[0:1];
    reg signed [66:0] area,fb,fc,xb,xc,yb,yc,pa,pfb,pfc,pxb,pxc,pyb,pyc;
    reg [3:0] align,palign;
    reg [15:0] z0,z1,z2;
    reg signed [31:0] u0,u1,u2,v0,v1,v2;
    wire [1:0] ready,done;
    wire prep_done,prep_error;
    wire [255:0] z[0:1];
    wire [511:0] u[0:1],v[0:1];
    wire [271:0] a[0:1],b[0:1],c[0:1];
    wire [15:0] valid[0:1];
    genvar k;
    generate for(k=0;k<2;k=k+1) begin : Gen_DDA
        wire pd,pe;
        Incremental_Interpolator_Pipeline #(.LANES(16),.EARLY_ATTR(k),.OPT_TRAVERSAL(1),.PARALLEL_INIT(k),.VARIABLE_LATENCY(k)) dut
        (.clk(clk),.rst(rst),.init_start(init),.init_valid(init_valid),.area_q32(area),
         .f_start_bc(fb),.f_start_ca(fc),.step_x_bc(xb),.step_x_ca(xc),.step_y_bc(yb),.step_y_ca(yc),
         .align_pixels(align),.z0(z0),.z1(z1),.z2(z2),.u0(u0),.u1(u1),.u2(u2),.v0(v0),.v1(v1),.v2(v2),
         .interp_start(launch),.lane_enable(mask),.group_accepted(launch),.next_row(row_step),.last_row(last_row),.jump_four(jump),.init_wide(wide),
         .ready(ready[k]),.pixel_z_lanes(z[k]),.pixel_u_lanes(u[k]),.pixel_v_lanes(v[k]),
         .alpha_lanes(a[k]),.beta_lanes(b[k]),.gamma_lanes(c[k]),.interp_valid(valid[k]),.done(done[k]),
         .prep_start(prep),.prep_valid(prep_valid),.prep_area(pa),.prep_f_bc(pfb),.prep_f_ca(pfc),
         .prep_dx_bc(pxb),.prep_dx_ca(pxc),.prep_dy_bc(pyb),.prep_dy_ca(pyc),.prep_align(palign),
         .prep_done(pd),.prep_error(pe));
        always @(posedge clk or negedge rst)
        begin
            if(!rst) build_cycles[k]<=0;
            else if(init) build_cycles[k]<=0;
            else if(dut.state==3'd2) build_cycles[k]<=build_cycles[k]+1;
        end
        if(k==1) begin : Gen_Ready
            assign prep_done=pd;assign prep_error=pe;
        end
    end endgenerate
    task set_prep;
        input integer n;
        begin
            pa=-67'sd1048576-(n*7919);pfb=-67'sd123456+n*317;pfc=-67'sd543210+n*179;
            pxb=67'sd1234+n*13;pxc=-67'sd321-n*17;pyb=-67'sd4321+n*23;pyc=67'sd234+n*41;
            palign=n%16;prep_valid=1;
        end
    endtask
    integer i,j,checks=0;
    initial begin
        repeat(4)@(negedge clk);rst=1;set_prep(0);prep=1;
        @(negedge clk);prep=0;wait(prep_done);@(negedge clk);
        for(i=0;i<16;i=i+1)begin
            if(prep_error)$fatal(1,"FAIL_ATTR early division error");
            // Latch exactly the inputs used for the already-prepared triangle.
            area=pa;fb=pfb;fc=pfc;xb=pxb;xc=pxc;yb=pyb;yc=pyc;align=palign;
            z0=100+i*29;z1=400+i*31;z2=200+i*11;
            u0=-12000-i*333;u1=73000+i*29;u2=36000-i*719;
            v0=45000+i*197;v1=-19000-i*41;v2=21000+i*83;
            wide=i%2;init=1;@(negedge clk);init=0;
            // Next divider start coincides with the early DDA's ST_LOAD edge.
            set_prep(i+1);prep=1;@(negedge clk);prep=0;
            wait(&ready);@(negedge clk);
            if(build_cycles[0]!=15 || build_cycles[1]!=8)
                $fatal(1,"FAIL_ATTR build latency ref=%0d fast=%0d",build_cycles[0],build_cycles[1]);
            for(j=1;j<=16;j=j+1)
            begin
                if({Gen_DDA[0].dut.xqa[j],Gen_DDA[0].dut.xqb[j],Gen_DDA[0].dut.xra[j],Gen_DDA[0].dut.xrb[j],Gen_DDA[0].dut.xsz[j],Gen_DDA[0].dut.xsu[j],Gen_DDA[0].dut.xsv[j]} !==
                   {Gen_DDA[1].dut.xqa[j],Gen_DDA[1].dut.xqb[j],Gen_DDA[1].dut.xra[j],Gen_DDA[1].dut.xrb[j],Gen_DDA[1].dut.xsz[j],Gen_DDA[1].dut.xsu[j],Gen_DDA[1].dut.xsv[j]})
                    $fatal(1,"FAIL_ATTR offset face=%0d lane=%0d",i,j);
            end
            for(j=0;j<17;j=j+1)begin
                mask=16'hffff >> (j%5);row_step=(j%4==3);last_row=(j==16);
                jump=wide && !row_step && (j%5==0);
                if(jump) mask=0;
                launch=1;@(negedge clk);launch=0;jump=0;
                if({z[0],u[0],v[0],a[0],b[0],c[0],valid[0],done[0]} !==
                   {z[1],u[1],v[1],a[1],b[1],c[1],valid[1],done[1]})
                    $fatal(1,"FAIL_ATTR early/legacy mismatch face=%0d group=%0d",i,j);
                checks=checks+1;repeat(j%3)@(negedge clk);
            end
            wait(prep_done);@(negedge clk);
        end
        prep_valid=0;prep=1;@(negedge clk);prep=0;
        if(!prep_done || !prep_error)$fatal(1,"FAIL_ATTR invalid token");
        // Reset with an outstanding preparation and check that old done is gone.
        set_prep(2);prep=1;@(negedge clk);prep=0;repeat(5)@(negedge clk);rst=0;
        repeat(3)@(negedge clk);rst=1;repeat(4)@(negedge clk);
        if(prep_done)$fatal(1,"FAIL_ATTR reset stale result");
        if(checks!=272)$fatal(1,"FAIL_ATTR coverage");
        $display("PASS_ATTRIBUTE_OVERLAP faces=16 groups=272 bit_exact next_start invalid reset build15to8 jump");$stop;
    end
    initial begin #2000000;$fatal(1,"FAIL_ATTR watchdog");end
endmodule
