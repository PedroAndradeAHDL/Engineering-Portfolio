`timescale 1ns/1ps
// V516: real RTL checks of the split 34x34 product, registered attribute
// setup (including input change after accept) and simulated PLL periods.
module High_Frequency_TB;
    reg refclk=0,rst=0;
    always #10 refclk=~refclk;
    wire clk,mem,extclk,rxclk,vga,dac,locked;
    GPU_Clock_Generator pll(.inclk0(refclk),.reset_n(rst),.c0(clk),.c1(extclk),.c2(vga),.c3(dac),.c4(mem),.rx_clk(rxclk),.locked(locked));
    reg mul_start=0;
    reg signed [33:0] a=0,b=0;
    wire signed [67:0] product;
    wire mul_done,mul_busy;
    mul_full_parallel #(.WIDTH(34),.PIPE_SPLIT(1)) m
    (.clk(clk),.rst(rst),.start(mul_start),.a(a),.b(b),.full_product(product),.done(mul_done),.busy(mul_busy));
    reg attr_start=0,attr_valid=1;
    reg signed [66:0] area,fb,fc,xb,xc,yb,yc;
    reg [3:0] align;
    wire attr_ready,attr_error;
    wire [66:0] den;
    wire signed [83:0] q[0:5];
    wire [66:0] r[0:5];
    Triangle_Attribute_Setup #(.ALIGN_BITS(4)) at
    (.clk(clk),.rst(rst),.start(attr_start),.valid_triangle(attr_valid),.area_q32(area),.f_start_bc(fb),.f_start_ca(fc),
    .step_x_bc(xb),.step_x_ca(xc),.step_y_bc(yb),.step_y_ca(yc),.align_pixels(align),.ready(attr_ready),.error(attr_error),.den(den),
    .q0a(q[0]),.q0b(q[1]),.qxa(q[2]),.qxb(q[3]),.qya(q[4]),.qyb(q[5]),.r0a(r[0]),.r0b(r[1]),.rxa(r[2]),.rxb(r[3]),.rya(r[4]),.ryb(r[5]));
    reg signed [67:0] expected[0:511];
    integer sent=0,got=0;
    always @(posedge clk)
    begin
        if(rst)
        begin
            if(mul_start) begin expected[sent]=a*b;sent=sent+1;end
            // Observe previous registered output before NBA, exactly as downstream FSM.
            if(mul_done)
            begin
                if(got>=sent || product!==expected[got]) $fatal(1,"FAIL_HF multiply index=%0d",got);
                got=got+1;
            end
        end
    end
    task check_attr;
        input signed [66:0] ar,f_b,f_c,x_b,x_c,y_b,y_c;
        input [3:0] al;
        reg signed [66:0] f[0:5];
        reg signed [84:0] numerator,divisor,eq,er;
        reg [66:0] want_den;
        integer k;
        begin
            @(negedge clk);area=ar;fb=f_b;fc=f_c;xb=x_b;xc=x_c;yb=y_b;yc=y_c;align=al;attr_start=1;
            f[0]=f_b-x_b*al;f[1]=f_c-x_c*al;f[2]=x_b;f[3]=x_c;f[4]=y_b;f[5]=y_c;
            want_den=-ar;
            @(negedge clk);attr_start=0;
            // Upstream packet can be replaced immediately; all values must have been captured.
            area=0;fb=0;fc=0;xb=0;xc=0;yb=0;yc=0;align=0;
            wait(attr_ready || attr_error);@(negedge clk);
            if(attr_error || den!==want_den) $fatal(1,"FAIL_HF attribute denominator");
            divisor=$signed({18'd0,want_den});
            for(k=0;k<6;k=k+1)
            begin
                numerator=-$signed({{2{f[k][66]}},f[k],16'd0});
                eq=numerator/divisor;er=numerator%divisor;
                if(er<0) begin eq=eq-1;er=er+divisor;end
                if(q[k]!==eq[83:0] || r[k]!==er[66:0]) $fatal(1,"FAIL_HF attribute q/r lane=%0d",k);
            end
        end
    endtask
    realtime t0,t1,t2,t3;
    reg clocks_ok=0;
    initial
    begin
        @(posedge clk);t0=$realtime;@(posedge clk);if($realtime-t0<16.65 || $realtime-t0>16.68) $fatal(1,"FAIL_HF GPU clock");
        @(posedge mem);t1=$realtime;@(posedge mem);if($realtime-t1<9.08 || $realtime-t1>9.10) $fatal(1,"FAIL_HF MEM clock");
        @(posedge vga);t2=$realtime;@(posedge vga);if($realtime-t2<24.99 || $realtime-t2>25.01) $fatal(1,"FAIL_HF VGA clock");
        @(posedge dac);t3=$realtime;@(posedge dac);if($realtime-t3<24.99 || $realtime-t3>25.01) $fatal(1,"FAIL_HF DAC clock");
        clocks_ok=1;
    end
    integer i;
    reg signed [66:0] ra,rb,rc,rx,ry,rz,rw;
    initial
    begin
        repeat(4) @(negedge clk);rst=1;
        for(i=0;i<512;i=i+1)
        begin
            @(negedge clk);a={$random,$random};b={$random,$random};mul_start=1;
            if(i==0)begin a=34'sh200000000;b=34'sh200000000;end
            if(i==1)begin a=34'sh1ffffffff;b=34'sh200000000;end
            if(i==2)begin a=-1;b=1;end
        end
        @(negedge clk);mul_start=0;wait(got==512);@(negedge clk);
        check_attr(-67'sd1,67'sh40000000000000000,67'sh3ffffffffffffffff,67'sd0,67'sd0,67'sd1,-67'sd1,0);
        for(i=0;i<128;i=i+1)
        begin
            ra={$random,$random,$random};ra[66]=1;
            rb={$random,$random,$random};rc={$random,$random,$random};
            rx={$random,$random,$random};ry={$random,$random,$random};rz={$random,$random,$random};rw={$random,$random,$random};
            check_attr(ra,rb,rc,rx,ry,rz,rw,i%16);
        end
        @(negedge clk);area=-1;fb=2;fc=3;xb=4;xc=5;yb=6;yc=7;align=15;attr_start=1;
        @(negedge clk);attr_start=0;rst=0;
        repeat(3) @(negedge clk);rst=1;
        repeat(50) @(negedge clk);if(attr_ready || attr_error || mul_done) $fatal(1,"FAIL_HF stale reset");
        check_attr(-67'sd100,-67'sd12,67'sd12,67'sd7,-67'sd9,-67'sd3,67'sd2,15);
        if(!clocks_ok) $fatal(1,"FAIL_HF clocks not checked");
        $display("PASS_HIGH_FREQUENCY clock60 mem110 vga40 split_mul exact_attr reset");$stop;
    end
    initial begin #5000000;$fatal(1,"FAIL_HF watchdog");end
endmodule
