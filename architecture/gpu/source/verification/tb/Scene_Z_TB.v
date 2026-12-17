`timescale 1ns/1ps

module Scene_Z_TB;
    reg clk;
    reg rst;
    reg start_run;
    reg zoom_out_pulse;
    reg zoom_in_pulse;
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
    integer i;

    Scene_Controller #(
        .AUTO_REPEAT(1),
        .WAIT_FOR_SWAP(1),
        .LIVE_CONTROLS(1),
        .CAMERA_Z_INIT_Q16(32'sh0008_0000),
        .Z_STEP_Q16(32'sh0000_8000),
        // Original camera RTL with Q16.16-wide signed parameter limits.
        .Z_MIN_Q16(32'sh8000_0000),
        .Z_MAX_Q16(32'sh7FFF_FFFF),
        .USE_CATALOG(0)
    ) dut (.benchmark_mode(1'b0),
        .clk(clk),
        .rst(rst),
        .start_run(start_run),
        .gpu_ready(1'b1),
        .gpu_done(1'b1),
        .gpu_busy(1'b0),
        .frame_swapped(1'b1),
        .zoom_out_pulse(zoom_out_pulse),
        .zoom_in_pulse(zoom_in_pulse),
        .toggle_axis_pulse(1'b0),
        .toggle_model_pulse(1'b0), .reverse_models(1'b0), .speed_mode(1'b0),
        .model_ready(1'b1),
        .catalog_face_count(14'd6),
        .camera_z_live(camera_z_live),
        .rotate_y_live(rotate_y_live),
        .gpu_clear_frame(gpu_clear_frame),
        .gpu_start(gpu_start),
        .face_index(face_index),
        .model_select_active(model_select_active),
        .theta(theta),
        .frame_index(frame_index),
        .frame_done(frame_done),
        .rotation_done(rotation_done),
        .running(running)
    );

    initial
        clk = 1'b0;
    always #5 clk = !clk;

    task cycles;
        input integer count;
        integer j;
        begin
            for (j = 0; j < count; j = j + 1)
                @(negedge clk);
        end
    endtask

    task check;
        input condition;
        input [255:0] message;
        begin
            if (!condition)
                begin
                    $display("FAIL_Z_PARAM_ONLY %s request=%h live=%h", message, dut.requested_z, camera_z_live);
                    $stop;
                end
        end
    endtask

    task out_pulse;
        begin
            @(negedge clk);
            zoom_out_pulse = 1'b1;
            @(negedge clk);
            zoom_out_pulse = 1'b0;
        end
    endtask

    task in_pulse;
        begin
            @(negedge clk);
            zoom_in_pulse = 1'b1;
            @(negedge clk);
            zoom_in_pulse = 1'b0;
        end
    endtask

    initial
        begin
            rst = 1'b0;
            start_run = 1'b0;
            zoom_out_pulse = 1'b0;
            zoom_in_pulse = 1'b0;
            cycles(3);
            rst = 1'b1;
            cycles(3);
            check(dut.requested_z == 32'sh0008_0000, "initial camera Z");

            // 8 + 20 * 0.5 = 18. Old upper limit was 16.
            for (i = 0; i < 20; i = i + 1)
                out_pulse();
            check(dut.requested_z == 32'sh0012_0000, "upper old limit still active");
            check(camera_z_live == 32'sh0008_0000, "Z updated before frame boundary");

            // Start the scene, allow it to complete and commit camera Z at a swap.
            @(negedge clk);
            start_run = 1'b1;
            cycles(1);
            start_run = 1'b0;
            cycles(80);
            check(camera_z_live == 32'sh0012_0000, "no update after frame swap");

            // 18 - 40 * 0.5 = -2. Old lower limit was 4.
            for (i = 0; i < 40; i = i + 1)
                in_pulse();
            check(dut.requested_z == -32'sh0002_0000, "lower old limit still active");
            cycles(80);
            check(camera_z_live == -32'sh0002_0000, "negative Z not committed");

            // Protect the signed Q16.16 representation from arithmetic overflow.
            @(negedge clk);
            dut.requested_z = 32'sh7fff_fffe;
            out_pulse();
            check(dut.requested_z == 32'sh7fff_ffff, "overflow positive");
            @(negedge clk);
            dut.requested_z = 32'sh8000_0001;
            in_pulse();
            check(dut.requested_z == 32'sh8000_0000, "overflow negative");

            $display("PASS_Z_PARAM_ONLY old_limits_removed=1 signed_saturation=1 frame_commit=1");
            $stop;
        end
endmodule
