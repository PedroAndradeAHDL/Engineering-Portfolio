`timescale 1ns/1ps
module Scene_Stall_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst=0,start_run=0,gpu_done=0,geometry_ready=0;
    wire gpu_start,clear_frame,frame_done,rotation_done,running;
    wire [13:0] face_index;
    wire [4:0] model_select_active;
    wire [9:0] theta;
    wire [7:0] frame_index;
    wire signed [31:0] camera_z_live;
    wire rotate_y_live;
    integer ticks=0,starts=0;
    Scene_Controller #(.FRAME_COUNT(1),.AUTO_REPEAT(0),
                               .USE_CATALOG(1),.WAIT_FOR_SWAP(0)) dut
    (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(start_run),
        .gpu_ready(1'b1),.gpu_done(gpu_done),.gpu_busy(1'b0),
        .frame_swapped(1'b1),.zoom_out_pulse(1'b0),.zoom_in_pulse(1'b0),
        .toggle_axis_pulse(1'b0),.toggle_model_pulse(1'b0), .reverse_models(1'b0), .speed_mode(1'b0),
        .model_ready(1'b1),.geometry_ready(geometry_ready),
        .catalog_face_count(14'd6),
        .camera_z_live(camera_z_live),.rotate_y_live(rotate_y_live),
        .gpu_clear_frame(clear_frame),.gpu_start(gpu_start),
        .face_index(face_index),.model_select_active(model_select_active),
        .theta(theta),.frame_index(frame_index),.frame_done(frame_done),
        .rotation_done(rotation_done),.running(running)
    );
    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            gpu_done <= 0;
            ticks <= 0;
            starts <= 0;
            geometry_ready <= 0;
        end
        else
        begin
            ticks <= ticks+1;
            geometry_ready <= (ticks%13>=7);
            gpu_done <= gpu_start;
            if (gpu_start)
            begin
                if (!geometry_ready || face_index !== starts[13:0])
                    $fatal(1,"V528 scene started without valid geometry");
                starts <= starts+1;
            end
        end
    end
    initial
    begin
        repeat(5) @(negedge clk);rst=1;
        @(negedge clk);start_run=1;
        @(negedge clk);start_run=0;
        repeat(600) @(negedge clk);
        if (starts !== 6) $fatal(1,"V528 scene starts=%0d",starts);
        $display("PASS_SCENE_STALL starts=6 face_ready_gating=OK");
        $stop;
    end
endmodule
