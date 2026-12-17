`timescale 1ns/1ps
module Model_Read_Arbiter_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst_n=0,dv=0,gv=0,rsp=0,ready=1;
    reg [31:0] data=0;
    wire dr,gr,dresp,gresp,valid;
    wire [19:0] addr;
    wire [31:0] dd,gd;
    Model_Read_Arbiter_GPU dut
    (
        .clk(clk),.rst_n(rst_n),
        .dma_req_valid(dv),.dma_req_ready(dr),.dma_req_addr(20'h23456),
        .dma_rsp_valid(dresp),.dma_rsp_data(dd),
        .geom_req_valid(gv),.geom_req_ready(gr),.geom_req_addr(20'h34567),
        .geom_rsp_valid(gresp),.geom_rsp_data(gd),
        .bridge_req_valid(valid),.bridge_req_ready(ready),
        .bridge_req_addr(addr),.bridge_rsp_valid(rsp),.bridge_rsp_data(data)
    );
    initial
    begin
        repeat(5) @(negedge clk);rst_n=1;
        @(negedge clk);dv=1;gv=1;
        #1;
        if (!valid || !dr || gr || addr !== 20'h23456)
            $fatal(1,"V528 DMA priority invalid");
        @(negedge clk);dv=0;
        #1;
        if (dr || gr || valid) $fatal(1,"V528 accepted geometry before DMA response");
        repeat(3) @(negedge clk);
        rsp=1;data=32'hDEADBEEF;
        #1;
        if (!dresp || gresp || dd !== 32'hDEADBEEF)
            $fatal(1,"V528 DMA response routed incorrectly");
        @(negedge clk);rsp=0;
        #1;
        if (!gr || !valid || addr !== 20'h34567)
            $fatal(1,"V528 geometry request lost");
        @(negedge clk);gv=0;
        repeat(2) @(negedge clk);
        rsp=1;data=32'h81234567;
        #1;
        if (!gresp || dresp || gd !== 32'h81234567)
            $fatal(1,"V528 geometry response routed incorrectly");
        @(negedge clk);rsp=0;
        $display("PASS_READ_ARBITER priority=DMA no_overlap response_owner=OK");
        $stop;
    end
endmodule
