`timescale 1ns/1ps
// Real stream, arbitration and two-clock bridge; ordered delayed memory model.
module Geometry_Prefetch_TB;
    reg clk=0, mem_clk=0, rst=0;
    always #10 clk=~clk;
    always #4.545 mem_clk=~mem_clk;
    reg model_ready=0, render_start=0, dma_req=0;
    reg [4:0] model_id=0;
    reg [13:0] face_index=0,face_count=45;
    reg [19:0] base_addr=20'h5fff0, dma_addr=20'hd1357;
    wire req,req_ready,rsp,face_valid,fault,dma_ready,dma_rsp;
    wire [19:0] addr;
    wire [31:0] data,dma_data;
    wire [223:0] word_out;
    wire bridge_req,bridge_ready,bridge_rsp,mem_req,mem_ready,mem_rsp_ready;
    wire [19:0] bridge_addr,mem_addr;
    wire [31:0] bridge_data;
    reg mem_rsp=0;
    reg [31:0] mem_data=0;
    Geometry_SSRAM_Stream #(.FAST_STATIC(1)) stream
    (.clk(clk),.rst_n(rst),.model_ready(model_ready),.model_select(model_id),
     .face_index(face_index),.face_count(face_count),.geometry_base_word(base_addr),.render_start(render_start),
     .read_req_valid(req),.read_req_ready(req_ready),.read_req_addr(addr),.read_rsp_valid(rsp),.read_rsp_data(data),
     .face_valid(face_valid),.face_word(word_out),.fault(fault),.animation_tick(17'd0),.face_pose(),.face_pose_quad());
    Model_Read_Arbiter_GPU #(.GEOM_WINDOW(8)) arb
    (.clk(clk),.rst_n(rst),.dma_req_valid(dma_req),.dma_req_ready(dma_ready),.dma_req_addr(dma_addr),
     .dma_rsp_valid(dma_rsp),.dma_rsp_data(dma_data),.geom_req_valid(req),.geom_req_ready(req_ready),
     .geom_req_addr(addr),.geom_rsp_valid(rsp),.geom_rsp_data(data),.bridge_req_valid(bridge_req),
     .bridge_req_ready(bridge_ready),.bridge_req_addr(bridge_addr),.bridge_rsp_valid(bridge_rsp),.bridge_rsp_data(bridge_data));
    Model_Read_Bridge #(.COMMON_FIFO_RESET(1)) bridge
    (.clk_gpu(clk),.clk_mem(mem_clk),.rst_gpu_n(rst),.fifo_reset_n(rst),
     .gpu_req_valid(bridge_req),.gpu_req_ready(bridge_ready),.gpu_req_addr(bridge_addr),
     .gpu_rsp_valid(bridge_rsp),.gpu_rsp_ready(1'b1),.gpu_rsp_data(bridge_data),
     .mem_req_valid(mem_req),.mem_req_ready(mem_ready),.mem_req_addr(mem_addr),
     .mem_rsp_valid(mem_rsp),.mem_rsp_ready(mem_rsp_ready),.mem_rsp_data(mem_data));
    function [31:0] pattern;
        input [19:0] physical;
        begin pattern=32'h9a3c8000 ^ {12'd0,physical}; end
    endfunction
    function [19:0] map_addr;
        input integer logical;
        begin map_addr=logical<20'h60000 ? logical+20'h20000 : logical+20'h40000;end
    endfunction
    reg [19:0] saved_addr;
    integer delay_left=0,mem_cycles=0;
    reg pending=0;
    assign mem_ready=rst && !pending && !mem_rsp && mem_cycles%5!=0;
    always @(posedge mem_clk or negedge rst)
    begin
        if(!rst) begin pending<=0;delay_left<=0;mem_rsp<=0;mem_data<=0;mem_cycles<=0;saved_addr<=0;end
        else begin
            mem_cycles<=mem_cycles+1;
            if(mem_rsp && mem_rsp_ready)mem_rsp<=0;
            if(mem_req && mem_ready)begin pending<=1;saved_addr<=mem_addr;delay_left<=3+(mem_cycles%7);end
            else if(pending && delay_left!=0)delay_left<=delay_left-1;
            else if(pending && !mem_rsp)begin pending<=0;mem_rsp<=1;mem_data<=pattern(saved_addr);end
        end
    end
    integer max_pending=0,issued=0,received=0,dma_replies=0;
    always @(posedge clk or negedge rst)
    begin
        if(!rst)begin max_pending<=0;issued<=0;received<=0;dma_replies<=0;end
        else begin
            if(req && req_ready)issued<=issued+1;
            if(rsp)received<=received+1;
            if(arb.pending>max_pending)max_pending<=arb.pending;
            if(arb.pending>8 || stream.Gen_Prefetch.reserved>32 || stream.Gen_Prefetch.complete_count>32 || fault)
                $fatal(1,"FAIL_PREFETCH credits/fault");
            if(dma_rsp)begin
                if(dma_data!==pattern(dma_addr))$fatal(1,"FAIL_PREFETCH DMA ownership");
                dma_replies<=dma_replies+1;
            end
        end
    end
    integer i,j,old_issued;
    reg [223:0] expected;
    task consume;
        input integer idx;
        begin
            face_index=idx;
            wait(face_valid);@(negedge clk);
            for(j=0;j<7;j=j+1)expected[32*j+:32]=pattern(map_addr(base_addr+7*idx+j));
            if(word_out!==expected)$fatal(1,"FAIL_PREFETCH face=%0d got=%h expected=%h",idx,word_out,expected);
            render_start=1;@(negedge clk);render_start=0;
        end
    endtask
    initial begin
        repeat(6)@(negedge clk);rst=1;model_ready=1;
        wait(stream.Gen_Prefetch.reserved==32);repeat(1500)@(negedge clk);
        if(issued!=224 || received!=224 || !face_valid || max_pending<4)$fatal(1,"FAIL_PREFETCH full/parallel %0d %0d %0d",issued,received,max_pending);
        for(i=0;i<45;i=i+1)begin consume(i);repeat(i%3)@(negedge clk);end
        // Last face triggers next-frame prefetch, even before face_index wraps.
        repeat(70)@(negedge clk);consume(0);consume(1);
        wait(arb.pending>=4);@(negedge clk);
        model_ready=0;model_id=1;base_addr=20'h12345;face_count=37;face_index=0;dma_req=1;
        wait(dma_ready);@(posedge clk);@(negedge clk);dma_req=0;
        wait(dma_replies==1);@(negedge clk);model_ready=1;
        for(i=0;i<37;i=i+1)consume(i);
        // Reset with several reads in flight and ensure empty state on restart.
        wait(arb.pending>=4);@(negedge clk);rst=0;model_ready=0;
        repeat(8)@(negedge clk);rst=1;model_ready=1;face_index=0;
        for(i=0;i<37;i=i+1)consume(i);
        $display("PASS_GEOMETRY_PREFETCH window8 queue32 boundary wrap switch dma reset exact_faces");$stop;
    end
    initial begin #10000000;$fatal(1,"FAIL_PREFETCH watchdog");end
endmodule
