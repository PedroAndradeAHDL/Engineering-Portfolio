`timescale 1ns/1ps
// V529: KEY2 0..20 e retorna 0; KEY3/camera permanecem independentes.
module Scene_Model_Selection_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst=0;
    reg toggle=0;
    reg gpu_done=0;
    wire gpu_start,gpu_clear_frame,frame_done,rotation_done,running;
    wire [13:0] face_index;
    wire [9:0] theta;
    wire [7:0] frame_index;
    wire [4:0] model_select_active;
    wire signed [31:0] camera_z_live;
    wire rotate_y_live;
    integer k;
    Scene_Controller #(
        .FRAME_COUNT(1),.AUTO_REPEAT(1),.USE_CATALOG(1),
        .LIVE_CONTROLS(1),.WAIT_FOR_SWAP(1)
    ) dut
    (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(1'b1),
        .gpu_ready(1'b1),.gpu_done(gpu_done),.gpu_busy(1'b0),
        .frame_swapped(1'b1),.zoom_out_pulse(1'b0),.zoom_in_pulse(1'b0),
        .toggle_axis_pulse(1'b0),.toggle_model_pulse(toggle), .reverse_models(1'b0), .speed_mode(1'b0),
        .model_ready(1'b1),.geometry_ready(1'b1),.catalog_face_count(14'd6),
        .camera_z_live(camera_z_live),.rotate_y_live(rotate_y_live),
        .gpu_clear_frame(gpu_clear_frame),.gpu_start(gpu_start),
        .face_index(face_index),.model_select_active(model_select_active),
        .theta(theta),.frame_index(frame_index),.frame_done(frame_done),
        .rotation_done(rotation_done),.running(running)
    );
    always @(posedge clk or negedge rst)
    begin
        if(!rst)gpu_done<=0;
        else gpu_done<=gpu_start;
    end
    initial
    begin
        repeat(10) @(negedge clk);rst=1;
        repeat(100) @(negedge clk);
        for(k=1;k<=25;k=k+1)
        begin
            @(negedge clk);toggle=1;
            @(negedge clk);toggle=0;
            // A troca se confirma apos o proximo framebuffer swap.
            repeat(110) @(negedge clk);
            if(model_select_active !== (k%25))
                $fatal(1,"V527 KEY2 count=%d selected=%d expected=%d",k,model_select_active,k%25);
        end
        if(camera_z_live !== 32'sh0008_0000 || rotate_y_live !== 1'b1)
            $fatal(1,"V527 KEY2 altered camera or rotation axis");
        $display("PASS_KEY2_MODELS modulo=25");
        $stop;
    end
endmodule
