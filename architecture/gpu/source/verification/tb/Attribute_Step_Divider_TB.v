`timescale 1ns/1ps
module Attribute_Step_Divider_TB;
    reg clk=0, rst=0, start=0;
    always #5 clk=~clk;
    reg signed [83:0] n=0;
    reg [66:0] d=0;
    wire signed [83:0] q;
    wire [66:0] rem_out;
    wire busy,done,zero;
    integer i, tested=0, cyc, bit_id, expected_cycles;
    integer saved_cycles=0, shortest=44, longest=0;
    reg signed [83:0] rn;
    reg [66:0] rd;
    Attribute_Step_Divider dut(.clk(clk),.rst(rst),.start(start),.numerator(n),.denominator(d),.quotient(q),.remainder(rem_out),.busy(busy),.done(done),.div_by_zero(zero));
    task check;
        input signed [83:0] a;
        input [66:0] b;
        reg signed [84:0] aa,bb,eq,er;
        reg [83:0] mag;
        integer significant,expected;
        begin
            aa={a[83],a};bb={18'd0,b};
            mag=a[83] ? -a : a;
            significant=0;
            for(bit_id=0;bit_id<84;bit_id=bit_id+1)
                if(mag[bit_id]) significant=bit_id+1;
            expected=(significant==0) ? 2 : 44-4*((84-significant)/8);
            if(b!=0)
                begin
                    eq=aa/bb; er=aa%bb;
                    if(er<0) begin eq=eq-1;er=er+bb;end
                end
            else begin eq=0;er=0;end
            @(negedge clk);n=a;d=b;start=1;
            @(posedge clk);#1;
            if(b==0)
                begin
                    if(busy || !done || !zero || q!==84'd0 || rem_out!==67'd0)
                        $fatal(1,"FAIL_V542 divide by zero");
                end
            else
                begin
                    if(!busy || done || zero) $fatal(1,"FAIL_V542 start protocol");
                    @(negedge clk);start=0;
                    cyc=0;
                    while(!done && cyc<45)
                    begin
                        @(posedge clk);#1;cyc=cyc+1;
                        if(!done && !busy) $fatal(1,"FAIL_DIV busy dropped");
                    end
                    if(cyc!=expected) $fatal(1,"FAIL_DIV latency actual=%0d expected=%0d",cyc,expected);
                    saved_cycles=saved_cycles+43-cyc;
                    if(cyc<shortest) shortest=cyc;
                    if(cyc>longest) longest=cyc;
                    if(!done || busy || zero || q!==eq[83:0] || rem_out!==er[66:0])
                        $fatal(1,"FAIL_V542 quotient/remainder a=%h b=%h q=%h exp=%h rem=%h exp=%h",a,b,q,eq,rem_out,er);
                end
            @(negedge clk);start=0;
            @(posedge clk);#1;
            if(done) $fatal(1,"FAIL_V542 done not pulse");
            tested=tested+1;
        end
    endtask
    initial
        begin
            repeat(3) @(negedge clk);rst=1;
            check(84'sd0,67'd1); check(-84'sd5,67'd3);check(-84'sd6,67'd3);
            check(84'sd5,67'd3);check(84'sh800000000000000000000,67'd1);
            check(84'sh7ffffffffffffffffffff,67'h7ffffffffffffffff);
            check(84'sh800000000000000000000,67'h7ffffffffffffffff);
            check(84'sd123,67'd0);
            for(i=0;i<512;i=i+1)
                begin rn={$random,$random,$random};rd={$random,$random,$random};if(i%8==0)rd=i+1;check(rn,rd);end
            // Every magnitude boundary, both signs, plus sparse/random numerators.
            for(i=0;i<83;i=i+1)
            begin
                check(84'sd1 <<< i,67'd7);
                check(-(84'sd1 <<< i),67'd7);
            end
            for(i=0;i<256;i=i+1)
            begin
                rn={$random,$random,$random};rd={$random,$random,$random};
                check(rn >>> (i%84),rd==0 ? 67'd1 : rd);
            end
            // Reset before final correction. No stale done.
            @(negedge clk);n=-84'sd73;d=67'd5;start=1;
            @(negedge clk);start=0;
            wait(dut.finalizing);#1;
            if(!busy || done || !dut.finalizing) $fatal(1,"FAIL_V542 finalizing stage missing");
            #1;rst=0;#1;
            if(busy || done) $fatal(1,"FAIL_V542 reset finalization");
            repeat(3) @(negedge clk);rst=1;
            check(-84'sd73,67'd5);
            // Reset during normalization as well.
            @(negedge clk);n=84'sd1;d=67'd3;start=1;
            @(posedge clk);#1;rst=0;start=0;
            repeat(3) @(negedge clk);rst=1;
            repeat(3) @(negedge clk);
            if(done || busy) $fatal(1,"FAIL_DIV stale normalization");
            check(84'sd0,67'd1);
            if(shortest!=2 || longest!=44 || saved_cycles<=0) $fatal(1,"FAIL_DIV coverage");
            $display("PASS_ATTRIBUTE_DIVIDER variable_latency reset_final reset_normalize cases=%0d min=%0d max=%0d saved=%0d",tested,shortest,longest,saved_cycles);$stop;
        end
    initial begin #10000000;$fatal(1,"FAIL_V542 attribute watchdog");end
endmodule
