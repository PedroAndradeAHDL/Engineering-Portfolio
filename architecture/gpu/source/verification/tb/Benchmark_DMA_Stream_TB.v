`timescale 1ns/1ps
// Focused real RTL manager/DMA/arbiter/prefetch with actual GPUA data.
// Ordered SSRAM logical model with intermittent stalls; no electrical timing claim.
module Benchmark_DMA_Stream_TB;
    reg clk=0, rst=0;
    always #5 clk=~clk;
    reg [4:0] selected=0;
    reg benchmark_mode=1;
    reg boot_done=0;
    reg [13:0] face_index=0;
    reg render_start=0;
    reg [31:0] bench_rom[0:746139];
    initial $readmemh("verification/data/GPU_BENCHMARK_SSRAM_WORDS.hex",bench_rom);
    wire dma_start,dma_done,dma_fault,dma_busy,model_ready,manager_busy,manager_fault;
    wire [4:0] dma_model;
    wire [13:0] count;
    wire [19:0] base;
    wire dreq,dready,drsp,greq,gready,grsp,req,ready,rsp;
    wire [19:0] daddr,gaddr,addr;
    wire [31:0] ddata,gdata,data;
    wire tex_wr,geom_wr,face_valid,stream_fault;
    wire [11:0] tex_idx;
    wire [31:0] tex_data;
    wire [223:0] face_word;
    reg inject=0;
    reg [31:0] response_data=0;
    reg response_valid=0;
    integer cycles=0,texture_writes=0,checked_faces=0;
    wire [19:0] logical_addr = addr<20'h80000 ? addr-20'h20000 : addr-20'h40000;
    assign ready=rst && cycles%5!=0;
    assign rsp=response_valid;
    assign data=response_data;
    Model_Manager manager(.clk(clk),.rst_n(rst),.boot_done_sync(boot_done),.boot_fault_sync(1'b0),
        .selected_model(selected),.dma_start(dma_start),.dma_model(dma_model),.dma_done(dma_done),.dma_fault(dma_fault),
        .model_ready(model_ready),.load_busy(manager_busy),.fault(manager_fault));
    Model_DMA #(.ENABLE_BENCHMARK(1)) dma(.clk(clk),.rst_n(rst),.start(dma_start),.model_id(dma_model),
        .benchmark_mode(benchmark_mode),.asset_words(20'd746140),.read_req_valid(dreq),.read_req_ready(dready),.read_req_addr(daddr),
        .read_rsp_valid(drsp),.read_rsp_data(ddata),.geom_wr_en(geom_wr),.geom_wr_addr(),.geom_wr_data(),
        .tex_wr_en(tex_wr),.tex_wr_addr(tex_idx),.tex_wr_data(tex_data),.done(dma_done),.fault(dma_fault),.busy(dma_busy),
        .loaded_face_count(count),.geometry_base_word(base));
    Geometry_SSRAM_Stream #(.ENABLE_ANIMATION(1),.FAST_STATIC(1)) stream(.clk(clk),.rst_n(rst),.model_ready(model_ready),
        .model_select(selected),.face_index(face_index),.face_count(count),.geometry_base_word(base),.render_start(render_start),
        .read_req_valid(greq),.read_req_ready(gready),.read_req_addr(gaddr),.read_rsp_valid(grsp),.read_rsp_data(gdata),
        .face_valid(face_valid),.face_word(face_word),.fault(stream_fault),.animation_tick(17'd0),.face_pose(),.face_pose_quad());
    Model_Read_Arbiter_GPU #(.GEOM_WINDOW(8)) arb(.clk(clk),.rst_n(rst),.dma_req_valid(dreq),.dma_req_ready(dready),
        .dma_req_addr(daddr),.dma_rsp_valid(drsp),.dma_rsp_data(ddata),.geom_req_valid(greq),.geom_req_ready(gready),
        .geom_req_addr(gaddr),.geom_rsp_valid(grsp),.geom_rsp_data(gdata),.bridge_req_valid(req),.bridge_req_ready(ready),
        .bridge_req_addr(addr),.bridge_rsp_valid(rsp),.bridge_rsp_data(data));
    always @(posedge clk or negedge rst)
    begin
        if(!rst) begin response_valid<=0;response_data<=0;cycles<=0;texture_writes<=0;end
        else begin
            cycles<=cycles+1;response_valid<=req&&ready;
            if(req&&ready) begin
                if(!((addr>=20'h20000 && addr<20'h80000)||(addr>=20'hA0000)) || logical_addr>=746140)
                    $fatal(1,"FAIL_BENCH_DMA address %h logical %d",addr,logical_addr);
                response_data<=inject && logical_addr==5 ? 32'd15001 : bench_rom[logical_addr];
            end
            if(geom_wr || stream_fault) $fatal(1,"FAIL_BENCH_DMA unexpected geometry write/stream fault");
            if(tex_wr) begin
                if(tex_idx!==(texture_writes%4096) || tex_data!==bench_rom[742044+tex_idx])
                    $fatal(1,"FAIL_BENCH_DMA texture word %d",tex_idx);
                texture_writes<=texture_writes+1;
            end
        end
    end
    integer i,j,k;
    reg [223:0] expected;
    task consume;
        input integer index;
        begin
            face_index=index;
            @(negedge clk);while(!face_valid) @(negedge clk);
            for(k=0;k<7;k=k+1)expected[32*k+:32]=bench_rom[base+7*index+k];
            if(face_word!==expected) $fatal(1,"FAIL_BENCH_DMA model=%d face=%d",selected,index);
            render_start=1;@(negedge clk);render_start=0;checked_faces=checked_faces+1;
        end
    endtask
    task reset_case;
        begin
            @(negedge clk);rst=0;boot_done=0;face_index=0;render_start=0;
            repeat(5)@(negedge clk);rst=1;boot_done=1;
        end
    endtask
    initial begin
        reset_case;
        for(i=0;i<10;i=i+1) begin
            @(negedge clk);selected=i;face_index=0;
            @(negedge clk); while(!model_ready) @(negedge clk);
            if(count!==bench_rom[5+4*i][13:0] || base!==bench_rom[4+4*i][19:0] || manager_fault || dma_fault || texture_writes!=(i+1)*4096)
                $fatal(1,"FAIL_BENCH_DMA descriptor %d",i);
            // Entire 10K across chip boundary, entire 15K in second chip. Other entries: prefix + drain on switch.
            if(i==6 || i==9) begin
                for(j=0;j<count;j=j+1) consume(j);
                consume(0); // next-frame wrap
            end else begin
                for(j=0;j<40;j=j+1) consume(j);
            end
        end
        if(checked_faces!=25322) $fatal(1,"FAIL_BENCH_DMA face total %d",checked_faces);
        @(negedge clk);selected=10;wait(manager_fault);@(negedge clk);
        if(!dma_fault || model_ready || texture_writes!=40960) $fatal(1,"FAIL_BENCH_DMA ID rejection");
        selected=0;inject=1;reset_case;wait(manager_fault);@(negedge clk);
        if(!dma_fault || texture_writes!=0) $fatal(1,"FAIL_BENCH_DMA face limit");
        // Normal mode still rejects a 15K descriptor (same test data is intentionally not a normal catalog).
        selected=3;inject=0;benchmark_mode=0;reset_case;wait(manager_fault);@(negedge clk);
        if(!dma_fault || texture_writes!=0) $fatal(1,"FAIL_BENCH_DMA normal limit");
        $display("PASS_BENCH_DMA_STREAM ten_descriptors textures=40960 faces=25322 boundary wrap limits");$stop;
    end
    initial begin #20000000;$fatal(1,"FAIL_BENCH_DMA watchdog");end
endmodule
