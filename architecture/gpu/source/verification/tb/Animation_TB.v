`timescale 1ns/1ps
// Testa o streamer real + leitura de poses + adaptador real em todos os grupos.
// Vetores gerados por auditoria Python independente da implementacao RTL.
module Animation_TB;
    reg clk=0; always #5 clk=~clk;
    reg rst=0,open=0,render_start=0;
    reg [4:0] model_id=0;
    reg [13:0] index=0,face_count=0;
    reg [19:0] base_addr=0;
    reg [16:0] tick=0;
    wire req_valid,req_ready,face_valid,fault,quad,ready;
    wire [19:0] req_addr;
    wire [223:0] raw_face,transformed;
    wire [127:0] pose;
    reg rsp_valid=0,pending=0;
    reg [31:0] rsp_data=0;
    reg [19:0] held=0;
    integer delay_left=0,requests=0,cycles=0;
    reg [31:0] rom[0:768281];
    reg [646:0] vectors[0:2117];
    integer k,j,before_reads,expected_reads,previous_index;
    reg [646:0] v;
    reg [4:0] previous_model;
    reg [16:0] previous_tick;
    reg [9:0] previous_group;
    reg same_group;
    assign req_ready=!pending && cycles%5!=1;
    Geometry_SSRAM_Stream #(.ENABLE_ANIMATION(1),.FAST_STATIC(1)) u_stream
    (
        .clk(clk),.rst_n(rst),.model_ready(open),.model_select(model_id),.face_index(index),
        .face_count(face_count),.geometry_base_word(base_addr),.render_start(render_start),
        .read_req_valid(req_valid),.read_req_ready(req_ready),.read_req_addr(req_addr),
        .read_rsp_valid(rsp_valid),.read_rsp_data(rsp_data),.face_valid(face_valid),.face_word(raw_face),
        .fault(fault),.animation_tick(tick),.face_pose(pose),.face_pose_quad(quad)
    );
    Animation_Face_Adapter u_adapter
    (
        .clk(clk),.rst_n(rst),.frame_open(open),.model_id(model_id),.face_index(index),
        .face_valid(face_valid),.face_word(raw_face),.face_pose(pose),.face_pose_quad(quad),
        .ready(ready),.transformed_word(transformed)
    );
    always @(posedge clk)
    begin
        cycles<=cycles+1;rsp_valid<=0;
        if(req_valid && req_ready)
        begin
            if(req_addr<20'h20000 || (req_addr>=20'h80000 && req_addr<20'hA0000))
                $fatal(1,"FAIL_V580 framebuffer alias");
            held<=req_addr;pending<=1;delay_left<=2+(cycles%4);requests<=requests+1;
        end
        else if(pending)
        begin
            if(delay_left!=0)delay_left<=delay_left-1;
            else
            begin
                rsp_data<=rom[(held < 20'h80000) ? (held - 20'h20000) : (held - 20'hA0000 + 20'h60000)];
                pending<=0;rsp_valid<=1;
            end
        end
    end
    reg [4:0] timer_model=0;
    reg timer_clear=0,timer_done=0;
    wire [16:0] timer_tick;
    wire timer_open;
    Animation_Timer #(.TICK_CYCLES(2)) u_timer(.clk(clk),.rst_n(rst),.model_id(timer_model),
        .clear_frame(timer_clear),.frame_done(timer_done),.frame_tick(timer_tick),.frame_open(timer_open));
    task timer_snapshot;
        begin
            @(negedge clk);timer_clear=1;
            @(negedge clk);timer_clear=0;
        end
    endtask
    initial
    begin
        $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
        $readmemh("verification/data/animation_vectors.hex",vectors);
        repeat(4) @(negedge clk);rst=1;
        // Tempo real, congelado enquanto o quadro e desenhado.
        timer_model=23;repeat(9) @(negedge clk);timer_snapshot;
        if(!timer_open || timer_tick==0)$fatal(1,"FAIL_V580 timer start");
        j=timer_tick;repeat(20) @(negedge clk);
        if(timer_tick!=j)$fatal(1,"FAIL_V580 timer not frozen");
        timer_done=1;@(negedge clk);timer_done=0;
        if(timer_open)$fatal(1,"FAIL_V580 frame not closed");
        timer_model=24;@(negedge clk);
        if(timer_tick!=0)$fatal(1,"FAIL_V580 timer model reset");
        previous_model=31;previous_tick=0;previous_index=-1;previous_group=0;
        for(k=0;k<2118;k=k+1)
        begin
            v=vectors[k];
            same_group=(previous_model==v[4:0] && previous_tick==v[21:5] &&
                        previous_group==v[293:284] && previous_index+1==v[35:22]);
            if(!same_group)
            begin
                open=0;repeat(3) @(negedge clk);
                model_id=v[4:0];tick=v[21:5];index=v[35:22];face_count=v[49:36];base_addr=v[69:50];
                before_reads=requests;open=1;
            end
            else
            begin
                // A proxima face do grupo reaproveita a pose e o prefetch.
                before_reads=requests;index=v[35:22];
            end
            begin : WAIT_FACE
                for(j=0;j<2000;j=j+1)
                begin
                    @(negedge clk);
                    if(fault)$fatal(1,"FAIL_V580 stream fault vector %0d",k);
                    if(ready)disable WAIT_FACE;
                end
                $fatal(1,"FAIL_V580 timeout vector %0d model %0d face %0d",k,model_id,index);
            end
            if(raw_face!==v[293:70] || pose!==v[421:294] || quad!==v[422] || transformed!==v[646:423])
                $fatal(1,"FAIL_V580 vector %0d model %0d face %0d expected=%h actual=%h",k,model_id,index,v[646:423],transformed);
            // The animated route is demand-driven: keep the exact pose-cache check.
            // The static route uses a continuously filled 32-face FIFO, so the
            // number of requests at face_valid is not a per-face invariant.
            if(model_id>=21)
            begin
                expected_reads=7;
                if(v[293:284]!=0 && !same_group)expected_reads=expected_reads+(quad?2:4);
                if(requests-before_reads!=expected_reads)
                    $fatal(1,"FAIL_V580 pose cache vector=%0d requests=%0d expected=%0d",k,requests-before_reads,expected_reads);
            end
            else
            begin
                if(!same_group && requests-before_reads<7)
                    $fatal(1,"FAIL_V580 static incomplete read vector=%0d",k);
                // Advance the FIFO head using the same handshake as the GPU.
                // The next vector may already have been prefetched.
                render_start=1;
                @(negedge clk);render_start=0;
            end
            previous_model=model_id;previous_tick=tick;previous_index=index;previous_group=v[293:284];
        end
        // Static prefetch: the six-face pyramid fits entirely in the FIFO.
        // Check the complete transfer volume, then verify cached face 1.
        open=0;repeat(4) @(negedge clk);
        v=vectors[0];model_id=0;tick=0;index=0;face_count=6;base_addr=rom[4];
        before_reads=requests;open=1;
        wait(ready);@(negedge clk);
        if(raw_face!==v[293:70])$fatal(1,"FAIL_V580 prefetch first face");
        render_start=1;@(negedge clk);render_start=0;
        repeat(500) @(negedge clk);
        if(fault || pending || requests-before_reads!=42)
            $fatal(1,"FAIL_V580 prefetch total requests=%0d expected=42",requests-before_reads);
        before_reads=requests;index=1;v=vectors[1];#1;
        if(!ready || raw_face!==v[293:70] || transformed!==v[646:423])
            $fatal(1,"FAIL_V580 prefetch bypass");
        repeat(5) @(negedge clk);
        if(!ready || fault || requests!=before_reads)
            $fatal(1,"FAIL_V580 prefetch cached face unstable");
        $display("PASS_ANIMATION tracks_stream_transform_timer vectors=2118 requests=%0d",requests);$stop;
    end
    initial begin #100000000; $fatal(1,"FAIL_V580 watchdog");end
endmodule
