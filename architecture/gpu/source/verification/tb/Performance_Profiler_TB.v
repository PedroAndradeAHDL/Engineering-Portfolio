`timescale 1ns/1ps
// Accelerated timebase tests exact event counters, ratio, three mem events,
// FIFO snapshot across all three domains, and SW17/VBlank overlay behavior.
module Performance_Profiler_TB;
    reg gpu_clk=0,mem_clk=0,vga_clk=0,rst=0;
    always #10 gpu_clk=~gpu_clk;
    always #4.545 mem_clk=~mem_clk;
    always #12.5 vga_clk=~vga_clk;
    reg start=0,done=0,swapped=0,launch=0,sw17=0;
    reg [10:0] events=0;
    reg [15:0] coverage=0;
    reg [2:0] mem_events=0;
    integer mem_tick=0;
    wire [169:0] data_gpu,data_vga;
    wire valid_gpu,ready_gpu,valid_vga;
    reg [10:0] x=0;
    reg [9:0] y=0;
    wire [7:0] rgb;
    GPU_Performance_Counter #(.CLOCK_HZ(10000),.LANES(16),.MEM_WINDOW_BITS(10)) dut
        (.clk(gpu_clk),.rst_n(rst),.render_start(start),.render_done(done),.frame_swapped(swapped),
         .mailbox_ready(ready_gpu),.fifo_reset_n(rst),.profile_events(events),.profile_group_launch(launch),
         .profile_coverage(coverage),.clk_mem(mem_clk),.rst_mem(rst),.profile_mem_events(mem_events),
         .mailbox_data(data_gpu),.mailbox_valid(valid_gpu));
    Async_FIFO #(.WIDTH(170),.AW(3)) fifo
        (.wr_clk(gpu_clk),.rd_clk(vga_clk),.rst_n(rst),.wr_valid(valid_gpu),.wr_ready(ready_gpu),.wr_data(data_gpu),
         .rd_valid(valid_vga),.rd_ready(rst),.rd_data(data_vga));
    VGA_HUD hud
        (.clk(vga_clk),.rst_n(rst),.pixel_x(x),.pixel_y(y),.pixel_active(1'b1),.rgb_in(8'h55),
         .hsync_in(1'b1),.vsync_in(1'b1),.mailbox_data(data_vga),.mailbox_valid(valid_vga),.profile_enable_async(sw17),
         .rgb_out(rgb),.hsync_out(),.vsync_out());
    always @(negedge mem_clk)
        if(rst)
            begin
                mem_tick=mem_tick+1;
                mem_events={mem_tick%4==0,mem_tick%4<2,mem_tick%4<3};
            end
    task vblank;
        begin
            @(negedge vga_clk);x=0;y=600;
            @(negedge vga_clk);x=13;y=70;
            @(negedge vga_clk);
        end
    endtask
    integer k;
    initial
        begin
            repeat(5) @(negedge gpu_clk);rst=1;
            repeat(8) @(negedge gpu_clk);start=1;
            @(negedge gpu_clk);start=0;
            for(k=0;k<20;k=k+1)
                begin
                    events=11'b00000000001;
                    if(k<10) events[1]=1;
                    if(k<5) events[7]=1;
                    launch=(k<4);
                    case(k)
                        0: coverage=16'h00ff;
                        1: coverage=16'h000f;
                        2: coverage=16'hffff;
                        default: coverage=0;
                    endcase
                    @(negedge gpu_clk);
                end
            events=0;launch=0;coverage=0;
            repeat(3) @(negedge gpu_clk);done=1;
            events[10]=1;repeat(8) @(negedge gpu_clk);events=0;
            repeat(3) @(negedge gpu_clk);swapped=1;
            @(negedge gpu_clk);swapped=0;done=0;
            wait(valid_vga);@(negedge vga_clk);
            // At the next negedge, HUD has consumed the preceding valid edge.
            repeat(2) @(negedge vga_clk);
            if(hud.received_data[29:20]!==10'd20 || hud.received_data[39:30]!==10'd10 ||
               hud.received_data[99:90]!==10'd5 || hud.received_data[129:120]!==10'd8 ||
               hud.received_data[139:130]!==10'd43 || hud.received_data[149:140]!==10'd75 ||
               hud.received_data[159:150]!==10'd50 || hud.received_data[169:160]!==10'd25 ||
               hud.received_data[19:10]!==10'd1)
                $fatal(1,"FAIL_PROF metrics data=%h",hud.received_data);
            vblank;
            if(hud.profile_enabled || rgb!==8'h55) $fatal(1,"FAIL_PROF overlay disabled");
            sw17=1;repeat(4) @(negedge vga_clk);vblank;
            if(!hud.profile_enabled || rgb!==8'h1c || hud.profile_bcd[11:0]!==12'h020 || hud.profile_bcd[143:132]!==12'h043)
                $fatal(1,"FAIL_PROF overlay/BCD");
            sw17=0;repeat(4) @(negedge vga_clk);
            if(!hud.profile_enabled) $fatal(1,"FAIL_PROF midframe toggle");
            vblank;if(hud.profile_enabled || rgb!==8'h55) $fatal(1,"FAIL_PROF overlay restore");
            $display("PASS_PERFORMANCE_PROFILER events lane_ratio mem_window cdc sw17 vblank");$stop;
        end
    initial begin #1000000;$fatal(1,"FAIL_PROF watchdog");end
endmodule
