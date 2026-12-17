`timescale 1ns/1ps
module Model_Light_Fill_TB;
    reg clk=0; always #5 clk=~clk;
    reg rst=0,start=0;
    reg signed [31:0] nx=0,ny=0,nz=0;
    reg [4:0] model_id=0;
    wire [16:0] base_intensity,filled;
    wire done,valid;
    Face_Lighting lighting(.clk(clk),.rst(rst),.start(start),
        .normal_x(nx),.normal_y(ny),.normal_z(nz),
        .light_x(32'sd0),.light_y(32'sd0),.light_z(-32'sd65536),
        .intensity(base_intensity),.busy(),.done(done),.valid(valid));
    Model_Light_Fill fill(.model_id(model_id),.intensity_in(base_intensity),.intensity_out(filled));
    task check;
        input signed [31:0] z;
        input [16:0] expected;
        integer i;
        begin
            @(negedge clk); nz=z; start=1;
            @(negedge clk); start=0;
            begin : WAIT_DONE
                for(i=0;i<100;i=i+1)
                begin
                    @(negedge clk);
                    if(done) disable WAIT_DONE;
                end
                $fatal(1,"FAIL_V532 lighting timeout");
            end
            if(!valid || base_intensity!==expected) $fatal(1,"FAIL_V532 dot=%d expected=%d",base_intensity,expected);
        end
    endtask
    integer j;
    reg [16:0] wanted;
    initial
    begin
        repeat(3) @(negedge clk);rst=1;
        check(32'sd65536,17'd9830);
        for(j=0;j<32;j=j+1)
        begin
            model_id=j[4:0]; #1;
            wanted=(j==11||j==13||j==14||j==15||(j>=21&&j<=23))?17'd44645:17'd9830;
            if(filled!==wanted) $fatal(1,"FAIL_V532 fill id=%d got=%d expected=%d",j,filled,wanted);
        end
        model_id=5'd13;check(-32'sd32768,17'd32768);
        if(filled!==17'd53248) $fatal(1,"FAIL_V532 half light");
        check(-32'sd65536,17'd65536);
        if(filled!==17'd65536) $fatal(1,"FAIL_V532 full light");
        $display("PASS_LIGHT_FILL signed_dot and selective ambient");
        $stop;
    end
endmodule
