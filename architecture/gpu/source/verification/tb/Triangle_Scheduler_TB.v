`timescale 1ns/1ps
// Real Scene_Controller + GPU_Command_Controller. Independent variable-latency
// mock execution units; scoreboard follows accepted/captured/retired face IDs.
module Triangle_Scheduler_TB;
    reg clk=0, rst=0, start_run=0, swapped=0, geometry_ready=0, change_model=0;
    always #10 clk=~clk;
    wire ready,busy,done,draw_valid,clear,start,frame_done,running;
    wire [13:0] face_index;
    wire [4:0] model_id;
    wire vs_start,ts_start,rs_start,z_clear,fb_clear,rs_ready,ci,cv,cp,packet_good,drain,overlap;
    reg [7:0] clear_left=0, v_left=0,s_left=0,r_left=0,p_left=0;
    reg v_done=0,s_done=0,r_done=0,v_valid=0,s_valid=0;
    integer accepted=0,retired=0,v_id=-1,s_id=-1,r_id=-1;
    integer v_count=0,s_count=0,r_count=0,ticks=0,overlap_count=0,blocked_count=0;
    integer clear_count=0, clear_vs_overlap=0, clear_as_overlap=0;
    localparam integer FACES=48;
    function integer vgood;
        input integer id;
        begin vgood=(id%7 != 1); end
    endfunction
    function integer good;
        input integer id;
        begin good=vgood(id) && (id%5!=2); end
    endfunction
    Scene_Controller #(.FRAME_COUNT(1),.AUTO_REPEAT(0),.USE_CATALOG(1),.WAIT_FOR_SWAP(1),
                       .LIVE_CONTROLS(1),.EXTENDED_CONTROLS(1),.PIPELINED_SUBMIT(1),.OVERLAP_CLEAR(1)) scene
    (.benchmark_mode(1'b0),
        .clk(clk),.rst(rst),.start_run(start_run),.gpu_ready(ready),.gpu_busy(busy),.gpu_done(done),
        .frame_swapped(swapped),.zoom_out_pulse(1'b0),.zoom_in_pulse(1'b0),.toggle_axis_pulse(1'b0),
        .toggle_model_pulse(change_model),.reverse_models(1'b0),.speed_mode(1'b0),.model_ready(1'b1),
        .geometry_ready(geometry_ready),.catalog_face_count(14'd48),.camera_z_live(),.rotate_y_live(),
        .gpu_clear_frame(clear),.gpu_start(start),.face_index(face_index),.model_select_active(model_id),
        .theta(),.frame_index(),.frame_done(frame_done),.rotation_done(),.running(running),.profile_scene_events()
    );
    wire attr_start,cr,attr_good,attr_active;
    reg attr_done=0,attr_error=0;
    reg [7:0] a_left=0;
    integer a_id=-1,a_count=0,as_rs_overlap=0;
    GPU_Command_Controller #(.EARLY_ATTR(1),.OVERLAP_CLEAR(1)) ctrl
    (
        .clk(clk),.rst(rst),.clear_frame(clear),.start(start),.z_ready(clear_left==0),.fb_ready(ticks%4!=0),
        .z_clear_busy(clear_left!=0),.fb_clear_busy(clear_left!=0),.vertex_done(v_done),.vertex_valid(v_valid),
        .vertex_invalid_z(!v_valid),.vertex_overflow(1'b0),.vertex_div_zero(1'b0),.setup_done(s_done),.setup_valid(s_valid),
        .raster_done(r_done),.pixel_stage_valid(1'b0),.pixel_busy(p_left!=0),.pixel_stage_ready(ticks%3!=0),
        .ready(ready),.busy(busy),.done(done),.draw_valid(draw_valid),.vertex_start(vs_start),.setup_start(ts_start),
        .raster_start(rs_start),.z_clear_start(z_clear),.fb_clear_start(fb_clear),.rs_group_ready(rs_ready),
        .capture_input(ci),.capture_vertex(cv),.capture_packet(cp),.packet_setup_valid(packet_good),
        .profile_drain(drain),.profile_overlap(overlap),
        .attr_done(attr_done),.attr_error(attr_error),.attr_start(attr_start),
        .capture_raster(cr),.attr_packet_valid(attr_good),.profile_attr_active(attr_active)
    );
    always @(posedge clk or negedge rst)
        begin
            if(!rst)
                begin
                    clear_left<=0; v_left<=0; s_left<=0; r_left<=0; p_left<=0;
                    v_done<=0;s_done<=0;r_done<=0;v_valid<=0;s_valid<=0;
                    accepted<=0;retired<=0;v_id<=-1;s_id<=-1;r_id<=-1;
                    v_count<=0;s_count<=0;r_count<=0;ticks<=0;overlap_count<=0;blocked_count<=0;
                    clear_count<=0;geometry_ready<=0;clear_vs_overlap<=0;clear_as_overlap<=0;
                    a_left<=0;a_id<=-1;a_count<=0;attr_done<=0;attr_error<=0;as_rs_overlap<=0;
                end
            else
                begin
                    ticks<=ticks+1;
                    geometry_ready<=ticks%11<8;
                    v_done<=0;s_done<=0;r_done<=0;attr_done<=0;
                    if(z_clear || fb_clear)
                        begin
                            if(z_clear!==fb_clear || busy!==1 || accepted!=retired) $fatal(1,"FAIL_SCHED clear ownership");
                            clear_left<=80;clear_count<=clear_count+1;
                        end
                    else if(clear_left!=0) clear_left<=clear_left-1;
                    if(ci)
                        begin
                            if(!start || !ready || !geometry_ready || face_index!==accepted[13:0]) $fatal(1,"FAIL_SCHED submission");
                            v_id<=accepted;accepted<=accepted+1;
                        end
                    if(vs_start)
                        begin
                            if(v_left!=0 || v_id!=v_count) $fatal(1,"FAIL_SCHED vertex ordering");
                            v_count<=v_count+1;v_left<=3+v_id%9;
                        end
                    else if(v_left!=0)
                        begin v_left<=v_left-1;if(v_left==1) begin v_done<=1;v_valid<=vgood(v_id);end end
                    if(cv)
                        begin
                            if(v_left!=0 || v_id<0 || s_left!=0) $fatal(1,"FAIL_SCHED transfer VS");
                            s_id<=v_id;
                        end
                    if(ts_start)
                        begin
                            if(s_left!=0 || !vgood(s_id)) $fatal(1,"FAIL_SCHED invalid VS entered setup");
                            s_count<=s_count+1;s_left<=4+s_id%6;
                        end
                    else if(s_left!=0)
                        begin s_left<=s_left-1;if(s_left==1) begin s_done<=1;s_valid<=good(s_id);end end
                    if(cp)
                        begin
                            if(a_left!=0 || s_left!=0 || s_id!=a_count || packet_good!== (good(s_id)!=0))
                                $fatal(1,"FAIL_SCHED packet order/valid id=%0d",s_id);
                            a_id<=s_id;
                        end
                    if(attr_start)
                        begin
                            if(a_left!=0 || a_id!=a_count)$fatal(1,"FAIL_SCHED attr ownership");
                            a_count<=a_count+1;a_left<=good(a_id)?(8+a_id%11):1;
                            attr_error<=0;
                        end
                    else if(a_left!=0)
                        begin
                            a_left<=a_left-1;
                            if(a_left==1)begin attr_done<=1;attr_error<=!good(a_id);end
                        end
                    if(clear_left!=0 && v_left!=0) clear_vs_overlap<=clear_vs_overlap+1;
                    if(clear_left!=0 && a_left!=0) clear_as_overlap<=clear_as_overlap+1;
                    if(clear_left!=0 && (cr || rs_start)) $fatal(1,"FAIL_SCHED raster before clear");
                    if(cr)
                        begin
                            if(r_left!=0 || p_left!=0 || a_left!=0 || a_id!=r_count || attr_good!==(good(a_id)!=0))
                                $fatal(1,"FAIL_SCHED attr->raster order/valid/drain id=%0d",a_id);
                            r_id<=a_id;

                        end
                    if(rs_start)
                        begin
                            if(r_left!=0 || p_left!=0 || r_id!=r_count) $fatal(1,"FAIL_SCHED raster ownership");
                            r_count<=r_count+1;r_left<=good(r_id)?(20+r_id%17):1;
                        end
                    else if(r_left!=0 && rs_ready)
                        begin
                            r_left<=r_left-1;
                            if(r_left==1) begin r_done<=1;p_left<=good(r_id)?5:0;end
                        end
                    if(p_left!=0) p_left<=p_left-1;
                    if(done)
                        begin
                            if(r_id!=retired || draw_valid!== (good(retired)!=0) || p_left!=0)
                                $fatal(1,"FAIL_SCHED retirement id=%0d expected=%0d",r_id,retired);
                            retired<=retired+1;
                        end
                    if(attr_active && r_left!=0) as_rs_overlap<=as_rs_overlap+1;
                    if(overlap) overlap_count<=overlap_count+1;
                    if(!ready && accepted<FACES && !clear) blocked_count<=blocked_count+1;
                    if(frame_done && (busy || accepted!=FACES || retired!=FACES)) $fatal(1,"FAIL_SCHED premature fence");
                    if(!swapped && running && model_id!=0) $fatal(1,"FAIL_SCHED premature model switch");
                end
        end
    task launch;
        begin
            @(negedge clk);start_run=1;
            @(negedge clk);start_run=0;
        end
    endtask
    initial
        begin
            repeat(4) @(negedge clk);rst=1;launch;
            wait(accepted>=5 && overlap);@(negedge clk);rst=0;
            repeat(4) @(negedge clk);rst=1;launch;
            wait(accepted>=8);@(negedge clk);change_model=1;
            @(negedge clk);change_model=0;
            wait(frame_done);repeat(12) @(negedge clk);
            if(accepted!=FACES || retired!=FACES || clear_count!=1 || overlap_count<10 || as_rs_overlap<10 || clear_vs_overlap==0 || clear_as_overlap==0 || blocked_count<10 || model_id!=0)
                $fatal(1,"FAIL_SCHED summary accepted=%0d retired=%0d overlap=%0d",accepted,retired,overlap_count);
            swapped=1;@(negedge clk);swapped=0;
            repeat(2) @(negedge clk);
            if(running || model_id!=1) $fatal(1,"FAIL_SCHED swap/model commit");
            $display("PASS_TRIANGLE_SCHEDULER ordered=48 four_stages attr_overlap stalls invalid reset frame_commit");$stop;
        end
    initial begin #2000000;$fatal(1,"FAIL_SCHED watchdog");end
endmodule
