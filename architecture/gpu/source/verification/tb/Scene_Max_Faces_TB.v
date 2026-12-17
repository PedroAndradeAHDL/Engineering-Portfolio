`timescale 1ns/1ps
// Contador de faces 14-bit deve produzir exatamente 9024 triangulos.
module Scene_Max_Faces_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst=0,start_run=0,gpu_done=0;
    wire gpu_start,gpu_clear_frame,frame_done,rotation_done,running;
    wire [13:0] face_index;
    wire [9:0] theta;
    wire [7:0] frame_index;
    wire [4:0] model_select_active;
    wire signed [31:0] camera_z_live;
    wire rotate_y_live;
    integer starts=0, cycles=0;
    Scene_Controller #(.FRAME_COUNT(1),.AUTO_REPEAT(0),.USE_CATALOG(1),.LIVE_CONTROLS(0)) dut
    (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(start_run),
        .gpu_ready(1'b1),.gpu_done(gpu_done),.gpu_busy(1'b0),
        .frame_swapped(1'b1),.zoom_out_pulse(1'b0),.zoom_in_pulse(1'b0),
        .toggle_axis_pulse(1'b0),.toggle_model_pulse(1'b0), .reverse_models(1'b0), .speed_mode(1'b0),
        .model_ready(1'b1),.geometry_ready(1'b1),.catalog_face_count(14'd9024),
        .camera_z_live(camera_z_live),.rotate_y_live(rotate_y_live),
        .gpu_clear_frame(gpu_clear_frame),.gpu_start(gpu_start),
        .face_index(face_index),.model_select_active(model_select_active),
        .theta(theta),.frame_index(frame_index),.frame_done(frame_done),
        .rotation_done(rotation_done),.running(running)
    );
    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            gpu_done<=0;
            starts<=0;
        end
        else
        begin
            gpu_done<=gpu_start;
            if(gpu_start)
            begin
                if(face_index !== starts[13:0])
                    $fatal(1,"V527 SCENE face=%d expected=%d",face_index,starts);
                starts<=starts+1;
            end
        end
    end
    initial
    begin
        repeat(10) @(negedge clk);rst=1;
        @(negedge clk);start_run=1;
        @(negedge clk);start_run=0;
        begin : WAIT_SCENE
            for(cycles=0;cycles<100000;cycles=cycles+1)
            begin
                @(negedge clk);
                if(frame_done && starts==9024) disable WAIT_SCENE;
            end
            $fatal(1,"V527 SCENE timeout starts=%d",starts);
        end
        if(starts !== 9024 || face_index !== 14'd9023)
            $fatal(1,"V527 SCENE incomplete starts=%d face=%d",starts,face_index);
        $display("PASS_SCENE_9024 starts=9024 last_face=9023");
        $stop;
    end
endmodule
