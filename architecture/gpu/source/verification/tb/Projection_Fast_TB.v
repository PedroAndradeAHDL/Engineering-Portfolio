`timescale 1ns/1ps
module Projection_Fast_TB;
    reg clk=0,rst=0,start=0;
    always #10 clk=~clk;
    reg signed [31:0] z=4097;
    wire [1:0] done,busy,zero,ov,ix;
    wire signed [31:0] result[0:1];
    wire [47:0] q[0:1];
    wire [31:0] r[0:1];
    localparam [47:0] NUM=48'h019000000000;
    genvar g;
    generate for(g=0;g<2;g=g+1)
    begin : Gen_Div
        div_q_fixed_parallel #(.WIDTH(32),.FRAC_BITS(16),.BITS_PER_STAGE(g?2:3),
            .SKIP_MSB_BITS(g?19:0),.ROUND_NEAREST_EVEN(1),.SATURATE(1)) dut
        (
            .clk(clk),.rst(rst),.start(start),.a(32'sh01900000),.b(z),
            .busy(busy[g]),.done(done[g]),.result(result[g]),.div_by_zero(zero[g]),
            .overflow(ov[g]),.inexact(ix[g]),.quotient_mag(q[g]),.remainder_mag(r[g])
        );
    end endgenerate
    reg [31:0] den[0:4095];
    integer sent=0,received[0:1],cycle=0,first[0:1];
    integer i,k;
    reg [47:0] eq;
    reg [31:0] er;
    reg [48:0] rounded;
    always @(posedge clk)
    begin
        if(!rst)
        begin
            cycle=0;sent=0;received[0]=0;received[1]=0;first[0]=0;first[1]=0;
        end
        else
        begin
            cycle=cycle+1;
            if(start)
            begin den[sent]=z;sent=sent+1;end
            for(k=0;k<2;k=k+1)
                if(done[k])
                begin
                    if(received[k]>=sent) $fatal(1,"FAIL_PROJECTION spurious done");
                    eq=NUM/den[received[k]];er=NUM%den[received[k]];
                    rounded={1'b0,eq}+(({1'b0,er}<<1)>den[received[k]] || (({1'b0,er}<<1)==den[received[k]] && eq[0]));
                    if(q[k]!==eq || r[k]!==er || result[k]!==rounded[31:0] || zero[k]!==1'b0 || ov[k]!==1'b0 || ix[k] !== (er!=0))
                        $fatal(1,"FAIL_PROJECTION k=%0d z=%h q=%h exp=%h",k,den[received[k]],q[k],eq);
                    if(received[k]==0)first[k]=cycle;
                    received[k]=received[k]+1;
                end
        end
    end
    // Compare full projectors, including the generic fallback for NEAR_Z=0.
    reg pstart=0;
    reg signed [31:0] px=0,py=0,pz=4097;
    wire [3:0] pb,pdone;
    wire [292:0] projected[0:3];
    genvar h;
    generate for(h=0;h<4;h=h+1)
    begin : Gen_Projector
        wire signed [31:0] x1,y1,z1,x2,y2,z2,x3,y3,z3;
        wire valid,invalid,zero,overflow,inexact;
        Vertex_Projector #(.NEAR_Z(h<2 ? 32'sd4096 : 32'sd0),.FAST_PROJECTION(h%2)) dut
        (
            .clk(clk),.rst(rst),.start(pstart),
            .v1x(px),.v1y(py),.v1z(pz),.v2x(-px),.v2y(py),.v2z(pz),
            .v3x(px),.v3y(-py),.v3z(pz),
            .v1x_Out(x1),.v1y_Out(y1),.v1z_Out(z1),
            .v2x_Out(x2),.v2y_Out(y2),.v2z_Out(z2),
            .v3x_Out(x3),.v3y_Out(y3),.v3z_Out(z3),
            .busy(pb[h]),.done(pdone[h]),.valid(valid),.invalid_z(invalid),
            .div_by_zero(zero),.overflow(overflow),.inexact(inexact)
        );
        assign projected[h]={valid,invalid,zero,overflow,inexact,x1,y1,z1,x2,y2,z2,x3,y3,z3};
    end endgenerate
    reg [3:0] pseen=0;
    always @(posedge clk or negedge rst)
    begin
        if(!rst) pseen<=0;
        else if(pstart) pseen<=0;
        else pseen<=pseen | pdone;
    end
    task check_projection;
        input signed [31:0] x,y,d;
        begin
            @(negedge clk);px=x;py=y;pz=d;pstart=1;
            @(negedge clk);pstart=0;
            wait(&pseen);@(negedge clk);
            if(|pb || projected[0]!==projected[1] || projected[2]!==projected[3])
                $fatal(1,"FAIL_PROJECTION projector mismatch z=%h",d);
            if(projected[0][291] !== (d<=4096) || projected[2][291] !== (d<=0))
                $fatal(1,"FAIL_PROJECTION near policy z=%h",d);
            if(d==4097 && x==65536 && (!projected[0][292] || $signed(projected[0][287:256])<=32'sd52428800))
                $fatal(1,"FAIL_PROJECTION close offscreen vertex rejected");
        end
    endtask
    initial
    begin
        repeat(3) @(negedge clk);rst=1;
        // Full-rate starts, gaps, near plane, exact and rounded cases.
        for(i=0;i<2048;i=i+1)
        begin
            @(negedge clk);start=1;
            case(i)
                0:z=4097;1:z=4098;2:z=65536;3:z=32'h7fffffff;
                4:z=32'h01900000;5:z=8192;
                default: z=4097+($random & 32'h3fffffff);
            endcase
            if(i%31==30) begin @(negedge clk);start=0;repeat(2) @(negedge clk);end
        end
        @(negedge clk);start=0;wait(received[0]==sent && received[1]==sent);
        @(negedge clk);
        if(sent!=2048 || first[0]-first[1]!=1) $fatal(1,"FAIL_PROJECTION latency/count");
        // Abort an in-flight operation with async reset and verify no stale done.
        start=1;z=5000;@(negedge clk);start=0;rst=0;repeat(2) @(negedge clk);rst=1;
        repeat(25) @(negedge clk);
        if(|busy || |done || received[0]!=0 || received[1]!=0) $fatal(1,"FAIL_PROJECTION reset");
        check_projection(65536,65536,4097); // valid, projects far beyond screen
        check_projection(-65536,65536,4096); // existing near-plane rule
        check_projection(65536,-65536,0);
        check_projection(65536,65536,-1);
        check_projection(1,1,1); // fallback, may report overflow as before
        check_projection(65536,65536,2048);
        check_projection(32'sh7fffffff,32'sh80000000,4097); // overflow behavior
        check_projection(-65536,65536,32'sh7fffffff);
        $display("PASS_PROJECTION_FAST exact_q_r_round flags throughput reset");$stop;
    end
    initial begin #1000000;$fatal(1,"FAIL_PROJECTION timeout");end
endmodule
