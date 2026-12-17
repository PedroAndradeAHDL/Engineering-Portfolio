`timescale 1ns/1ps
// Scene counters, frame-boundary navigation and benchmark reference pose/rotation.
module Benchmark_Scene_TB;
    reg clk=0,rst=0,start=0,swap=0,advance=0,reverse=0,speed=0,up=0,down=0,axis=0;
    // Clock de simulacao: periodo de 10 ns (100 MHz).
    always #5 clk = ~clk;
    reg benchmark_mode=1;
    reg [13:0] count=15000;
    wire [13:0] face;
    wire [4:0] model;
    wire [9:0] theta;
    wire signed [31:0] z;
    wire axis_y,clear,draw,frame_done;
    integer starts=0,frames=0;
    Scene_Controller #(.ENABLE_BENCHMARK(1),.AUTO_REPEAT(1),.WAIT_FOR_SWAP(1),.LIVE_CONTROLS(1),.EXTENDED_CONTROLS(1),
        .TIME_ROTATION_ENABLE(1),.ANGLE_TICK_CYCLES(2),.USE_CATALOG(1),.PIPELINED_SUBMIT(1),.OVERLAP_CLEAR(1)) dut
        (.clk(clk),.rst(rst),.start_run(start),.gpu_ready(1'b1),.gpu_done(1'b1),.gpu_busy(1'b0),.frame_swapped(swap),
         .zoom_out_pulse(down),.zoom_in_pulse(up),.toggle_axis_pulse(axis),.toggle_model_pulse(advance),.reverse_models(reverse),
         .speed_mode(speed),.benchmark_mode(benchmark_mode),.model_ready(1'b1),.geometry_ready(1'b1),.catalog_face_count(count),
         .camera_z_live(z),.rotate_y_live(axis_y),.gpu_clear_frame(clear),.gpu_start(draw),.face_index(face),.model_select_active(model),
         .theta(theta),.frame_index(),.frame_done(frame_done),.rotation_done(),.running(),.profile_scene_events());
    always @(posedge clk or negedge rst) begin
        if(!rst) begin starts<=0;frames<=0;end
        else begin
            if(clear) begin starts<=0;frames<=frames+1;end
            if(draw) begin
                if(face!==starts[13:0] || starts>=count) $fatal(1,"FAIL_BENCH_SCENE face %d expected %d",face,starts);
                starts<=starts+1;
            end
        end
    end
    task commit;
        begin swap=1;@(negedge clk);swap=0;wait(clear);@(negedge clk);end
    endtask
    task next_model;
        input backwards;
        input [4:0] want;
        begin
            wait(frame_done);@(negedge clk);reverse=backwards;advance=1;@(negedge clk);advance=0;
            commit;
            if(model!==want || theta!==0 || z!==32'sd262144 || dut.mechanical_speed!==0)
                $fatal(1,"FAIL_BENCH_SCENE navigation/reference model=%d want=%d z=%d theta=%d",model,want,z,theta);
        end
    endtask
    integer i;
    reg [9:0] hold_theta;
    initial begin
        repeat(5)@(negedge clk);rst=1;start=1;@(negedge clk);start=0;
        wait(clear);@(negedge clk);
        if(z!==32'sd262144 || theta!==0 || dut.mechanical_speed!==0) $fatal(1,"FAIL_BENCH_SCENE initial pose");
        wait(frame_done);@(negedge clk);
        if(starts!=15000 || face!==14'd14999) $fatal(1,"FAIL_BENCH_SCENE 15K count %d",starts);
        // Raise speed, hold until phase advances, then commit at swap.
        speed=1;up=1;@(negedge clk);up=0;repeat(30)@(negedge clk);
        if(theta!==0) $fatal(1,"FAIL_BENCH_SCENE changed angle before swap");
        count=6;commit;
        if(theta===0 || dut.mechanical_speed!==1) $fatal(1,"FAIL_BENCH_SCENE speed");
        wait(frame_done);@(negedge clk);down=1;axis=1;@(negedge clk);down=0;axis=0;
        commit;hold_theta=theta;
        if(axis_y!==0 || dut.mechanical_speed!==0) $fatal(1,"FAIL_BENCH_SCENE axis/stop");
        wait(frame_done);@(negedge clk);commit;
        if(theta!==hold_theta) $fatal(1,"FAIL_BENCH_SCENE stopped angle drift");
        next_model(1,9);next_model(0,0);
        for(i=1;i<10;i=i+1)next_model(0,i);
        next_model(0,0);
        @(negedge clk);rst=0;benchmark_mode=0;repeat(5)@(negedge clk);rst=1;start=1;@(negedge clk);start=0;
        wait(clear);@(negedge clk);
        if(z!==32'sd524288 || dut.legacy_speed!==4) $fatal(1,"FAIL_BENCH_SCENE legacy initial");
        wait(frame_done);@(negedge clk);reverse=1;advance=1;@(negedge clk);advance=0;commit;
        if(model!==24) $fatal(1,"FAIL_BENCH_SCENE legacy wrap");
        $display("PASS_BENCH_SCENE faces=15000 rest spin axis wrap10 wrap25");$stop;
    end
    initial begin #2000000;$fatal(1,"FAIL_BENCH_SCENE watchdog");end
endmodule
