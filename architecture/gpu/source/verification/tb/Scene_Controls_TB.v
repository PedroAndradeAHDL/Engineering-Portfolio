`timescale 1ns/1ps
module Scene_Controls_TB;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst = 0;
    reg [2:0] keys = 3'b111;
    reg [1:0] switches = 0;
    reg axis_event = 0;
    reg swapped = 1;
    reg ready = 1;
    reg gpu_done = 0;
    wire [2:0] events;
    wire [1:0] stable_switches;
    wire [4:0] model;
    wire signed [31:0] z;
    wire axis_y;
    wire [9:0] theta;
    wire clear_frame, gpu_start, frame_done, rotation_done, running;
    wire [13:0] face;
    wire [7:0] frame_index;
    integer i, repeats0 = 0, repeats1 = 0, repeats2 = 0;
    integer old_count, old_model;
    reg [9:0] held_angle, legacy_angle;
    reg signed [31:0] held_z;

    genvar k;
    generate for (k=0;k<3;k=k+1) begin : gen_keys
        Button_Pulse #(.REPEAT_ENABLE(1),.FIRST_CYCLES(12),.REPEAT_CYCLES(5)) u_key
            (.clk(clk),.rst(rst),.button_n(keys[k]),.pulse(events[k]));
    end endgenerate
    Control_Switch_Sync #(.STABLE_CYCLES(4)) u_switches
        (.clk(clk),.rst(rst),.switches(switches),.stable(stable_switches));
    Scene_Controller #(
        .FRAME_COUNT(128),.AUTO_REPEAT(1),.WAIT_FOR_SWAP(1),.USE_CATALOG(1),
        .LIVE_CONTROLS(1),.TIME_ROTATION_ENABLE(1),.ANGLE_TICK_CYCLES(3),
        .EXTENDED_CONTROLS(1),.Z_MIN_Q16(32'sh8000_0000),.Z_MAX_Q16(32'sh7fff_ffff)
    ) dut (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(1'b1),.gpu_ready(1'b1),.gpu_done(gpu_done),.gpu_busy(1'b0),
        .frame_swapped(swapped),.zoom_out_pulse(events[0]),.zoom_in_pulse(events[1]),
        .toggle_axis_pulse(axis_event),.toggle_model_pulse(events[2]),
        .reverse_models(stable_switches[0]),.speed_mode(stable_switches[1]),
        .model_ready(ready),.geometry_ready(1'b1),.catalog_face_count(14'd2),
        .camera_z_live(z),.rotate_y_live(axis_y),.gpu_clear_frame(clear_frame),.gpu_start(gpu_start),
        .face_index(face),.model_select_active(model),.theta(theta),.frame_index(frame_index),
        .frame_done(frame_done),.rotation_done(rotation_done),.running(running)
    );
    always @(posedge clk or negedge rst)
        begin
            if (!rst) gpu_done <= 0;
            else gpu_done <= gpu_start;
        end
    always @(posedge clk)
        if (rst)
            begin
                if (events[0]) repeats0 <= repeats0 + 1;
                if (events[1]) repeats1 <= repeats1 + 1;
                if (events[2]) repeats2 <= repeats2 + 1;
            end
    task cycles;
        input integer n;
        integer j;
        begin for (j=0;j<n;j=j+1) @(negedge clk); end
    endtask
    task verify;
        input condition;
        input [8*100-1:0] message;
        begin if (condition !== 1'b1) $fatal(1,"FAIL_CONTROLS %0s model=%0d z=%0d theta=%0d",message,model,z,theta); end
    endtask
    task click;
        input integer key;
        begin
            keys[key]=0; cycles(5); keys[key]=1; cycles(35);
        end
    endtask
    task mode;
        input [1:0] value;
        begin
            switches=value; cycles(12); verify(stable_switches==value,"switch sync");
        end
    endtask
    task axis_click;
        begin axis_event=1; cycles(1); axis_event=0; cycles(35); end
    endtask
    initial
        begin
            cycles(5); rst=1; cycles(40);
            verify(model==0 && z==32'sd524288 && dut.legacy_speed==4,"initial legacy settings");
            // Reject a short switch bounce.
            switches=2'b11; cycles(1); switches=0; cycles(12);
            verify(stable_switches==0,"switch debounce");
            old_count=repeats0; click(0);
            verify(repeats0==old_count+1 && z==32'sd557056,"single zoom event");
            old_count=repeats1; keys[1]=0; cycles(27); keys[1]=1; cycles(40);
            verify(repeats1==old_count+4,"hold initial + three repeats");
            verify(z==32'sd425984,"continuous legacy zoom");
            held_z=z;
            mode(2'b10); click(0); verify(dut.legacy_speed==3 && z==held_z,"speed mode down, no zoom");
            keys[0]=0; cycles(42); keys[0]=1; cycles(40);
            verify(dut.legacy_speed==0,"speed saturates at zero");
            held_angle=theta; cycles(40); verify(theta==held_angle,"stopped at current angle");
            axis_click(); verify(theta==held_angle && !axis_y,"axis change preserves scalar angle"); legacy_angle=theta;
            // Reverse wrap and three mechanics start from reference cameras and zero spin.
            mode(2'b01); click(2); verify(model==24,"reverse wrap 0->24");
            click(0); verify(dut.requested_z==held_z,"closing card ignores zoom");
            click(2); verify(model==23 && theta==0 && z==32'sd419430 && dut.mechanical_speed==0,"backhoe entry");
            click(1); verify(z==32'sd386662 && theta==0,"mechanical zoom in");
            click(0); verify(z==32'sd419430,"mechanical zoom out");
            keys[1]=0; cycles(100); keys[1]=1; cycles(40);
            verify(z==32'sd294912,"backhoe safe zoom minimum");
            mode(2'b11); click(1); verify(dut.mechanical_speed==1 && theta!=0,"mechanical spin starts");
            old_count=repeats1; keys[1]=0; cycles(27); keys[1]=1; cycles(40);
            verify(repeats1==old_count+4 && dut.mechanical_speed==5,"held speed increase");
            for(i=0;i<4;i=i+1) click(0);
            click(0); verify(dut.mechanical_speed==0,"mechanical spin stop");
            held_angle=theta; axis_click(); verify(theta==held_angle && axis_y,"mechanical axis preserves angle");
            click(2); verify(model==22 && theta==0 && z==32'sd301466 && dut.mechanical_speed==0,"engine entry");
            click(2); verify(model==21 && theta==0 && z==32'sd314573,"clock entry");
            // Hold while zooming to the lower bound.
            mode(2'b01); keys[1]=0; cycles(100); keys[1]=1; cycles(40);
            verify(z==32'sd245760,"mechanical safe zoom minimum");
            // Held KEY2 wraps repeatedly; while swap is blocked the visible state is frozen.
            swapped=0; cycles(40); old_model=model; held_z=z; old_count=repeats2;
            keys[2]=0; cycles(27); keys[2]=1; cycles(12);
            verify(repeats2==old_count+4,"held KEY2 repeats");
            verify(model==old_model && z==held_z,"no model or zoom change before swap");
            verify(dut.requested_model==17,"reverse requests accumulated modulo 25");
            swapped=1; cycles(40); verify(model==17 && z==32'sd425984 && dut.legacy_speed==0 && theta==legacy_angle,"legacy camera/speed/phase restored");
            mode(2'b00);
            for(i=18;i<=24;i=i+1)
                begin click(2); verify(model==i,"forward order"); end
            click(2); verify(model==0,"forward wrap 24->0");
            mode(2'b10); click(1); verify(dut.legacy_speed==1,"legacy speed resumes");
            // Both buttons cancel when pressed together.
            keys[1:0]=0; cycles(5); keys[1:0]=2'b11; cycles(40);
            verify(dut.legacy_speed==1,"simultaneous inc/dec neutral");
            rst=0; cycles(3); verify(model==0 && dut.legacy_speed==4 && dut.mechanical_speed==0,"reset defaults");
            $display("PASS_CONTROLS repeat reverse wrap speed zoom axis frame_commit reset");
            $stop;
        end
    initial begin #1000000; $fatal(1,"FAIL_CONTROLS timeout"); end
endmodule
