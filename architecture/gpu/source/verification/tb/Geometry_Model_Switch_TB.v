`timescale 1ns/1ps
// A troca de modelo durante uma resposta SSRAM pendente jamais pode
// misturar uma palavra do modelo anterior na primeira face do novo modelo.
module Geometry_Model_Switch_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst_n=0,model_ready=0,render_start=0;
    reg [4:0] model_select=0;
    reg [13:0] face_index=0,face_count=0;
    reg [19:0] geometry_base_word=0;
    wire geom_req_valid,geom_req_ready,geom_rsp_valid,face_valid,fault;
    wire [19:0] geom_req_addr;
    wire [31:0] geom_rsp_data;
    wire [223:0] face_word;
    wire bus_req_valid,bus_req_ready,bus_rsp_valid;
    wire [19:0] bus_req_addr;
    wire [31:0] bus_rsp_data;
    reg rsp_valid=0;
    reg [31:0] rsp_data=0;
    reg pending=0;
    reg [19:0] held_addr=0;
    integer delay_left=0,requests=0,j,k;
    reg [31:0] rom[0:768281];
    reg [223:0] expected;
    assign bus_req_ready=!pending;
    assign bus_rsp_valid=rsp_valid;
    assign bus_rsp_data=rsp_data;
    initial $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
    Geometry_SSRAM_Stream u_stream
    (
        .animation_tick(17'd0),.face_pose(),.face_pose_quad(),
        .clk(clk),.rst_n(rst_n),.model_ready(model_ready),
        .model_select(model_select),.face_index(face_index),
        .face_count(face_count),.geometry_base_word(geometry_base_word),
        .render_start(render_start),
        .read_req_valid(geom_req_valid),.read_req_ready(geom_req_ready),
        .read_req_addr(geom_req_addr),.read_rsp_valid(geom_rsp_valid),
        .read_rsp_data(geom_rsp_data),.face_valid(face_valid),
        .face_word(face_word),.fault(fault)
    );
    Model_Read_Arbiter_GPU u_arbiter
    (
        .clk(clk),.rst_n(rst_n),
        .dma_req_valid(1'b0),.dma_req_ready(),.dma_req_addr(20'd0),
        .dma_rsp_valid(),.dma_rsp_data(),
        .geom_req_valid(geom_req_valid),.geom_req_ready(geom_req_ready),
        .geom_req_addr(geom_req_addr),.geom_rsp_valid(geom_rsp_valid),
        .geom_rsp_data(geom_rsp_data),
        .bridge_req_valid(bus_req_valid),.bridge_req_ready(bus_req_ready),
        .bridge_req_addr(bus_req_addr),.bridge_rsp_valid(bus_rsp_valid),
        .bridge_rsp_data(bus_rsp_data)
    );
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            pending <= 0;
            requests <= 0;
            held_addr <= 0;
            delay_left <= 0;
            rsp_valid <= 0;
            rsp_data <= 0;
        end
        else
        begin
            rsp_valid <= 0;
            if (bus_req_valid && bus_req_ready)
            begin
                pending <= 1;
                held_addr <= bus_req_addr;
                delay_left <= 8;
                requests <= requests+1;
            end
            else if (pending && delay_left>0)
                delay_left <= delay_left-1;
            else if (pending)
            begin
                rsp_valid <= 1;
                rsp_data <= rom[held_addr-20'h20000];
                pending <= 0;
            end
        end
    end
    initial
    begin
        repeat(6) @(negedge clk);rst_n=1;
        @(negedge clk);
        model_ready=1;
        model_select=0;
        geometry_base_word=rom[4];
        face_count=14'd6;
        begin : WAIT_OLD_REQ
            for(k=0;k<80;k=k+1)
            begin
                @(negedge clk);
                if (requests>0) disable WAIT_OLD_REQ;
            end
            $fatal(1,"V528 first old request not issued");
        end
        // Forca cancelamento enquanto o primeiro READ do modelo 0 esta em voo.
        model_ready=0;
        model_select=1;
        face_count=14'd56;
        geometry_base_word=rom[8];
        @(negedge clk);model_ready=1;
        begin : WAIT_NEW_FACE
            for(k=0;k<600;k=k+1)
            begin
                @(negedge clk);
                if (face_valid) disable WAIT_NEW_FACE;
            end
            $fatal(1,"V528 new face did not arrive after model switch");
        end
        expected=224'd0;
        for(j=0;j<7;j=j+1)
            expected[j*32+:32]=rom[rom[8]+j];
        if (face_word !== expected || fault)
            $fatal(1,"V528 old model contamination after pending response");
        // Atualiza para face seguinte usando o prefetch.
        render_start=1;
        @(negedge clk);render_start=0;
        @(negedge clk);face_index=14'd1;
        begin : WAIT_NEXT_FACE
            for(k=0;k<500;k=k+1)
            begin
                @(negedge clk);
                if (face_valid) disable WAIT_NEXT_FACE;
            end
            $fatal(1,"V528 next face not prefetched");
        end
        expected=224'd0;
        for(j=0;j<7;j=j+1)
            expected[j*32+:32]=rom[rom[8]+7+j];
        if (face_word !== expected || fault)
            $fatal(1,"V528 next model face mismatch");
        $display("PASS_STREAM_MODEL_SWITCH old_pending=drained new_model=1 faces=2");
        $stop;
    end
endmodule
