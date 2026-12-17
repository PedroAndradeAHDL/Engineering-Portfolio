`timescale 1ns/1ps
module Texture_Cache_TB;
    reg clk=0;
    always #10 clk=~clk;
    reg [15:0] rd_en=0;
    reg [223:0] rd_addr=0;
    wire [127:0] rd_data;
    reg wr_en=0;
    reg [11:0] wr_addr=0;
    reg [31:0] wr_data=0;
    Texture_Cache #(.LANES(16)) dut(.clk(clk),.rd_en(rd_en),.rd_addr(rd_addr),.rd_data(rd_data),.wr_en(wr_en),.wr_addr(wr_addr),.wr_data(wr_data));
    function [7:0] texel;
        input integer address,epoch;
        begin texel=address[7:0] ^ address[13:6] ^ (epoch ? 8'h5a : 8'ha5); end
    endfunction
    reg [127:0] expected;
    integer i,j,k,a,epoch;
    initial
    begin
        expected=0;
        for(epoch=0;epoch<2;epoch=epoch+1)
        begin
            for(i=0;i<4096;i=i+1)
            begin
                @(negedge clk);wr_en=1;rd_en=0;wr_addr=i;
                wr_data={texel(i*4+3,epoch),texel(i*4+2,epoch),texel(i*4+1,epoch),texel(i*4,epoch)};
            end
            for(i=0;i<1024;i=i+1)
            begin
                @(negedge clk);wr_en=0;rd_en=16'hffff;
                // Permutation visits all 16384 byte addresses, with distinct
                // addresses on each port, including first/last words.
                for(j=0;j<16;j=j+1)
                begin
                    a=((i*16+j)*8191)&16383;
                    rd_addr[14*j+:14]=a;
                    expected[8*j+:8]=texel(a,epoch);
                end
                @(posedge clk);#1;
                if(rd_data!==expected) $fatal(1,"FAIL_TEXTURE read epoch=%0d group=%0d got=%h exp=%h",epoch,i,rd_data,expected);
            end
            for(k=0;k<128;k=k+1)
            begin
                @(negedge clk);rd_en=(k==0)?16'd0:16'h8421 ^ (k*16'h1235);
                for(j=0;j<16;j=j+1)
                begin
                    a=(k*97+j*641)&16383;
                    rd_addr[14*j+:14]=a;
                    if(rd_en[j]) expected[8*j+:8]=texel(a,epoch);
                end
                @(posedge clk);#1;
                if(rd_data!==expected) $fatal(1,"FAIL_TEXTURE hold epoch=%0d mask=%h got=%h exp=%h",epoch,rd_en,rd_data,expected);
            end
        end
        $display("PASS_TEXTURE_16LANE all_texels reload independent_ports hold");$stop;
    end
    initial begin #1000000;$fatal(1,"FAIL_TEXTURE watchdog");end
endmodule
