`timescale 1ns/1ps
// Bench integrado DMA textura + arbiter GPU30 + streaming SSRAM.
// V530: compara TODAS as 90590 faces dos 21 modelos no mapa SSRAM duplo.
module Geometry_Streaming_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst_n=0,start=0,model_ready=0,render_start=0;
    reg [4:0] model_id=0;
    reg [13:0] face_index=0;
    wire dma_req_valid,dma_req_ready,dma_rsp_valid;
    wire [19:0] dma_req_addr;
    wire [31:0] dma_rsp_data;
    wire geom_wr_en,tex_wr_en;
    wire [13:0] geom_wr_addr,loaded_face_count;
    wire [223:0] geom_wr_data;
    wire [11:0] tex_wr_addr;
    wire [31:0] tex_wr_data;
    wire dma_done,dma_fault,dma_busy;
    wire [19:0] geometry_base_word;
    wire geom_req_valid,geom_req_ready,geom_rsp_valid,face_valid,geom_fault;
    wire [19:0] geom_req_addr;
    wire [31:0] geom_rsp_data;
    wire [223:0] face_word;
    wire bus_req_valid,bus_req_ready,bus_rsp_valid;
    wire [19:0] bus_req_addr;
    wire [31:0] bus_rsp_data;
    reg mem_rsp_valid=0;
    reg [31:0] mem_rsp_data=0;
    reg [19:0] mem_addr=0;
    integer pending_cycles=0;
    integer tick=0,model,face,j,cycles,texels=0,geom_reads=0,dma_reads=0;
    integer counts[0:24];
    reg [31:0] rom[0:768281];
    reg [223:0] expected;
    assign bus_req_ready = (pending_cycles==0) && (tick%7 != 3);
    assign bus_rsp_valid = mem_rsp_valid;
    assign bus_rsp_data = mem_rsp_data;
    initial
    begin
        $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        counts[0]=6;
        counts[1]=56;
        counts[2]=92;
        counts[3]=2980;
        counts[4]=528;
        counts[5]=960;
        counts[6]=2208;
        counts[7]=3968;
        counts[8]=9024;
        counts[9]=2240;
        counts[10]=5438;
        counts[11]=5138;
        counts[12]=7684;
        counts[13]=4478;
        counts[14]=6552;
        counts[15]=5242;
        counts[16]=296;
        counts[17]=3346;
        counts[18]=1172;
        counts[19]=7464;
        counts[20]=7464;
        counts[21]=3668;
        counts[22]=4916;
        counts[23]=3514;
        counts[24]=2156;

        if (rom[3] !== 32'd25 || rom[1] !== 32'd768282)
            $fatal(1,"V528 invalid ROM header");
    end
    Model_DMA u_dma
    (.benchmark_mode(1'b0),.asset_words(20'd0),
        .clk(clk),.rst_n(rst_n),.start(start),.model_id(model_id),
        .read_req_valid(dma_req_valid),.read_req_ready(dma_req_ready),
        .read_req_addr(dma_req_addr),.read_rsp_valid(dma_rsp_valid),
        .read_rsp_data(dma_rsp_data),
        .geom_wr_en(geom_wr_en),.geom_wr_addr(geom_wr_addr),
        .geom_wr_data(geom_wr_data),.tex_wr_en(tex_wr_en),
        .tex_wr_addr(tex_wr_addr),.tex_wr_data(tex_wr_data),
        .done(dma_done),.fault(dma_fault),.busy(dma_busy),
        .loaded_face_count(loaded_face_count),
        .geometry_base_word(geometry_base_word)
    );
    Geometry_SSRAM_Stream u_stream
    (
        .animation_tick(17'd0),.face_pose(),.face_pose_quad(),
        .clk(clk),.rst_n(rst_n),.model_ready(model_ready),
        .model_select(model_id),.face_index(face_index),
        .face_count(loaded_face_count),.geometry_base_word(geometry_base_word),
        .render_start(render_start),
        .read_req_valid(geom_req_valid),.read_req_ready(geom_req_ready),
        .read_req_addr(geom_req_addr),.read_rsp_valid(geom_rsp_valid),
        .read_rsp_data(geom_rsp_data),.face_valid(face_valid),
        .face_word(face_word),.fault(geom_fault)
    );
    Model_Read_Arbiter_GPU u_arbiter
    (
        .clk(clk),.rst_n(rst_n),
        .dma_req_valid(dma_req_valid),.dma_req_ready(dma_req_ready),
        .dma_req_addr(dma_req_addr),.dma_rsp_valid(dma_rsp_valid),
        .dma_rsp_data(dma_rsp_data),
        .geom_req_valid(geom_req_valid),.geom_req_ready(geom_req_ready),
        .geom_req_addr(geom_req_addr),.geom_rsp_valid(geom_rsp_valid),
        .geom_rsp_data(geom_rsp_data),
        .bridge_req_valid(bus_req_valid),.bridge_req_ready(bus_req_ready),
        .bridge_req_addr(bus_req_addr),
        .bridge_rsp_valid(bus_rsp_valid),.bridge_rsp_data(bus_rsp_data)
    );
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            pending_cycles <= 0;
            mem_rsp_valid <= 0;
            mem_rsp_data <= 0;
            mem_addr <= 0;
            tick <= 0;
            texels <= 0;
            geom_reads <= 0;
            dma_reads <= 0;
        end
        else
        begin
            tick <= tick+1;
            mem_rsp_valid <= 0;
            if (bus_req_valid && bus_req_ready)
            begin
                if (!((bus_req_addr >= 20'h20000 && bus_req_addr <= 20'h7FFFF) ||
                      (bus_req_addr >= 20'hA0000 && bus_req_addr <= 20'hFFFFF)))
                    $fatal(1,"V529 SSRAM address %h outside reserved asset ranges",bus_req_addr);
                if (pending_cycles != 0)
                    $fatal(1,"V528 overlapping memory requests");
                mem_addr <= bus_req_addr;
                pending_cycles <= 2+(tick%5);
            end
            else if (pending_cycles>0)
            begin
                pending_cycles <= pending_cycles-1;
                if (pending_cycles==1)
                begin
                    mem_rsp_valid <= 1;
                    mem_rsp_data <= rom[(mem_addr < 20'h80000) ?
                                       (mem_addr - 20'h20000) :
                                       (mem_addr - 20'hA0000 + 20'h60000)];
                end
            end
            if (geom_wr_en)
                $fatal(1,"V528 geometry was copied to BRAM");
            if (tex_wr_en)
            begin
                if (tex_wr_addr !== texels[11:0] ||
                    tex_wr_data !== rom[rom[6+model*4]+texels])
                    $fatal(1,"V528 texture model=%0d texel=%0d",model,texels);
                texels <= texels+1;
            end
            if (geom_req_valid && geom_req_ready)
                geom_reads <= geom_reads+1;
            if (dma_req_valid && dma_req_ready)
                dma_reads <= dma_reads+1;
        end
    end
    task run_model;
        input integer mid;
        integer old_geom,old_dma,timeout;
        begin
            @(negedge clk);
            model=mid;
            model_id=mid[4:0];
            model_ready=0;
            render_start=0;
            face_index=0;
            old_geom=geom_reads;
            old_dma=dma_reads;
            start=1;
            @(negedge clk);start=0;
            begin : DMA_WAIT
                for(timeout=0;timeout<200000;timeout=timeout+1)
                begin
                    @(negedge clk);
                    if (dma_fault) $fatal(1,"V528 DMA fault model=%0d",mid);
                    if (dma_done) disable DMA_WAIT;
                end
                $fatal(1,"V528 DMA timeout model=%0d",mid);
            end
            if (texels != 4096 || loaded_face_count != counts[mid] ||
                geometry_base_word != rom[4+4*mid] ||
                dma_reads-old_dma != 4100)
                $fatal(1,"V528 metadata/texture error model=%0d texels=%0d",mid,texels);
            if (face_valid) $fatal(1,"V528 model must not be valid before enable");
            @(negedge clk);model_ready=1;
            for(face=0;face<counts[mid];face=face+1)
            begin
                @(negedge clk);
                face_index=face[13:0];
                begin : FACE_WAIT
                    for(timeout=0;timeout<500;timeout=timeout+1)
                    begin
                        @(negedge clk);
                        if (geom_fault) $fatal(1,"V528 stream fault model=%0d face=%0d",mid,face);
                        if (face_valid) disable FACE_WAIT;
                    end
                    $fatal(1,"V528 face timeout model=%0d face=%0d",mid,face);
                end
                expected=224'd0;
                for(j=0;j<7;j=j+1)
                    expected[j*32+:32]=rom[rom[4+4*mid]+face*7+j];
                if (face_word !== expected)
                    $fatal(1,"V528 face content mismatch model=%0d face=%0d",mid,face);
                render_start=1;
                @(negedge clk);render_start=0;
            end
            @(negedge clk);
            if (geom_reads-old_geom != counts[mid]*7)
                $fatal(1,"V528 requests model=%0d got=%0d expected=%0d",mid,geom_reads-old_geom,counts[mid]*7);
            $display("PASS_MODEL model=%0d faces=%0d geom_reads=%0d texture_words=4096",mid,counts[mid],geom_reads-old_geom);
            model_ready=0;
            repeat(8) @(negedge clk);
            if (face_valid) $fatal(1,"V528 old geometry stayed valid");
        end
    endtask
    initial
    begin
        model=0;texels=0;
        repeat(6) @(negedge clk);rst_n=1;
        for(model=0;model<25;model=model+1)
        begin
            run_model(model);
            // DMA texel count reset between models without resetting the arbiter.
            @(negedge clk);
            // texels is managed by TB, not DUT; set during idle.
            texels=0;
        end
        $display("PASS_STREAM_25_MODELS 90590_faces all_words_exact dma_texture_only");
        $stop;
    end
endmodule
