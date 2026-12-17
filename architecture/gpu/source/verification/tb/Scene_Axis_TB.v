`timescale 1ns/1ps
module Scene_Axis_TB;
    reg clk;
    reg rst;
    reg key3_n;
    reg pll_locked;
    wire axis_pulse;
    wire long_reset;
    wire signed [31:0] camera_z_live;
    wire rotate_y_live;
    wire gpu_clear_frame;
    wire gpu_start;
    wire [13:0] face_index;
    wire [4:0] model_select_active;
    wire [9:0] theta;
    wire [7:0] frame_index;
    wire frame_done;
    wire rotation_done;
    wire running;

    Button_ShortLong #(.LONG_PRESS_CYCLES(25)) key_control
    (
        .clk(clk),.rst_n(pll_locked),.button_n(key3_n),
        .short_pulse(axis_pulse),.long_reset_hold(long_reset)
    );

    Scene_Controller #(
        .AUTO_REPEAT(1),
        .WAIT_FOR_SWAP(1),
        .LIVE_CONTROLS(1),
        .CAMERA_Z_INIT_Q16(32'sh0008_0000),
        .Z_MIN_Q16(32'sh8000_0000),
        .Z_MAX_Q16(32'sh7FFF_FFFF),
        .USE_CATALOG(0)
    ) dut (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(1'b1),.gpu_ready(1'b1),
        .gpu_done(1'b1),.gpu_busy(1'b0),.frame_swapped(1'b1),
        .zoom_out_pulse(1'b0),.zoom_in_pulse(1'b0),
        .toggle_axis_pulse(axis_pulse),.toggle_model_pulse(1'b0), .reverse_models(1'b0), .speed_mode(1'b0),
        .model_ready(1'b1),.catalog_face_count(14'd6),
        .camera_z_live(camera_z_live),.rotate_y_live(rotate_y_live),
        .gpu_clear_frame(gpu_clear_frame),.gpu_start(gpu_start),
        .face_index(face_index),.model_select_active(model_select_active),
        .theta(theta),.frame_index(frame_index),.frame_done(frame_done),
        .rotation_done(rotation_done),.running(running)
    );

    initial clk=1'b0;
    always #5 clk=~clk;
    task wait_cycles;
        input integer n;
        integer j;
        begin
            for(j=0;j<n;j=j+1)
                @(negedge clk);
        end
    endtask
    initial
    begin
        pll_locked=1'b0;
        key3_n=1'b1;
        rst=1'b0;
        wait_cycles(5);
        pll_locked=1'b1;
        rst=1'b1;
        wait_cycles(18);
        if (!rotate_y_live)
        begin
            $display("FAIL_AXIS incorrect initial Y axis");
            $stop;
        end
        @(negedge clk); key3_n=1'b0;
        wait_cycles(7);
        @(negedge clk); key3_n=1'b1;
        wait_cycles(80);
        if (rotate_y_live || dut.requested_axis_y)
        begin
            $display("FAIL_AXIS short press did not change to X");
            $stop;
        end
        if (camera_z_live !== 32'sh0008_0000)
        begin
            $display("FAIL_AXIS camera Z was modified");
            $stop;
        end
        @(negedge clk); key3_n=1'b0;
        wait_cycles(7);
        @(negedge clk); key3_n=1'b1;
        wait_cycles(80);
        if (!rotate_y_live || !dut.requested_axis_y)
        begin
            $display("FAIL_AXIS second short press did not restore Y");
            $stop;
        end
        $display("PASS_KEY3_AXIS_SCENE Y_X_Y=PASS camera_Z_unchanged=PASS");
        $stop;
    end
endmodule
