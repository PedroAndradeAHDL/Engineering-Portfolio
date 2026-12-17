`timescale 1ns/1ps
// V510: metricas GPU50, controlador SSRAM110 e HUD VGA40.
// FPS = swaps confirmados por segundo; nao e o refresh do VGA.
// GPU ms = duracao do quadro (inclui limpeza; exclui espera de VBlank).
// Um contador modulo CLOCK_HZ e outro modulo CLOCK_HZ/1000:
// nao ha divisores combinacionais em tempo de execucao.
// Snapshots em FIFO assincrona; o HUD nao recebe sinais do datapath diretamente.
module GPU_Performance_Counter
    #(
        parameter integer CLOCK_HZ = 30000000,
        parameter integer LANES = 16,
        parameter integer MEM_WINDOW_BITS = 24
    )
    (
        input clk,
        input rst_n,
        input render_start,
        input render_done,
        input frame_swapped,
        input mailbox_ready,
        input fifo_reset_n,
        input [10:0] profile_events,
        input profile_group_launch,
        input [LANES-1:0] profile_coverage,
        input clk_mem, input rst_mem, input [2:0] profile_mem_events,
        output reg [169:0] mailbox_data,
        output reg mailbox_valid
    );
        localparam integer CYCLES_PER_MS = CLOCK_HZ / 1000;
        localparam integer SECOND_BITS = (CLOCK_HZ < 2) ? 1 : $clog2(CLOCK_HZ);
        localparam integer MS_BITS = (CYCLES_PER_MS < 2) ? 1 : $clog2(CYCLES_PER_MS);

        reg [SECOND_BITS-1:0] sec_cycles;
        reg [MS_BITS-1:0] ms_cycles;
        reg [9:0] swaps_this_second;
        reg [9:0] ms_accumulator;
        reg [9:0] ms_latest;
        reg rendering;
        reg render_done_prev;

        // Each independent event is accumulated in tenths of milliseconds.
        // Counts overlap by design; not a decomposition into exclusive states.
        localparam integer TENTH_CYCLES=CLOCK_HZ/10000;
        localparam integer TENTH_BITS=$clog2(TENTH_CYCLES<2?2:TENTH_CYCLES);
        reg profiling;
        reg [10:0] events_q;
        reg [TENTH_BITS-1:0] sub_count [0:10];
        reg [9:0] tenth_count [0:10];
        reg [109:0] pending_profile;
        reg [119:0] latest_profile;
        // Register the population count before its accumulator. The event is
        // qualified by an actual Z read launch (coverage before depth testing).
        reg launch_q;
        reg [$clog2(LANES+1)-1:0] coverage_q;
        reg [31:0] lane_slots, lane_covered;
        // Balanced tree avoids a serial chain of 16 additions in profiler.
        localparam integer POP_W=$clog2(LANES+1);
        localparam integer POP_N=(1<<$clog2(LANES));
        wire [POP_W-1:0] pop_tree[1:2*POP_N-1];
        genvar pc;
        generate
            for(pc=0;pc<POP_N;pc=pc+1)
            begin : Gen_Pop_Leaf
                if(pc<LANES) assign pop_tree[POP_N+pc]={{(POP_W-1){1'b0}},profile_coverage[pc]};
                else assign pop_tree[POP_N+pc]=0;
            end
            for(pc=1;pc<POP_N;pc=pc+1)
            begin : Gen_Pop_Node
                assign pop_tree[pc]=pop_tree[pc*2]+pop_tree[pc*2+1];
            end
        endgenerate
        // 7-bit restoring quotient, evaluated one bit per cycle after swap.
        // No general combinational divider on the rendering datapath.
        reg [38:0] ratio_rem, ratio_trial;
        reg [6:0] ratio_q, ratio_bit;
        reg ratio_running;
        wire [39:0] ratio_diff={1'b0,ratio_rem}-{1'b0,ratio_trial};
        wire ratio_ge=!ratio_diff[39];
        wire [6:0] ratio_next=ratio_q | (ratio_ge ? ratio_bit : 7'd0);
        integer k;
        always @(posedge clk or negedge rst_n)
            begin
                if (!rst_n)
                    begin
                        profiling<=0; events_q<=0; launch_q<=0; coverage_q<=0;
                        lane_slots<=0; lane_covered<=0; pending_profile<=0; latest_profile<=0;
                        ratio_rem<=0; ratio_trial<=0; ratio_q<=0; ratio_bit<=0; ratio_running<=0;
                        for(k=0;k<11;k=k+1)
                            begin sub_count[k]<=0; tenth_count[k]<=0; end
                    end
                else
                    begin
                        events_q<=profile_events;
                        launch_q<=profile_group_launch;
                        coverage_q<=pop_tree[1];
                        if(render_start)
                            begin
                                profiling<=1; lane_slots<=0; lane_covered<=0;
                                for(k=0;k<11;k=k+1)
                                    begin sub_count[k]<=0; tenth_count[k]<=0; end
                            end
                        else if(profiling)
                            begin
                                // Sample registered events. End-of-frame snapshot
                                // can differ by one cycle, below display resolution.
                                for(k=0;k<11;k=k+1)
                                    if(events_q[k] && tenth_count[k]<999)
                                        begin
                                            if(sub_count[k]==TENTH_CYCLES-1)
                                                begin sub_count[k]<=0; tenth_count[k]<=tenth_count[k]+1'b1; end
                                            else sub_count[k]<=sub_count[k]+1'b1;
                                        end
                                if(launch_q)
                                    begin lane_slots<=lane_slots+LANES; lane_covered<=lane_covered+coverage_q; end
                                if(frame_swapped)
                                    begin
                                        profiling<=0;
                                        for(k=0;k<11;k=k+1) pending_profile[10*k+:10]<=tenth_count[k];
                                        ratio_rem<=({7'd0,lane_covered}<<6)+({7'd0,lane_covered}<<5)+({7'd0,lane_covered}<<2);
                                        ratio_trial<=({7'd0,lane_slots}<<6);
                                        ratio_q<=0; ratio_bit<=7'd64; ratio_running<=1;
                                    end
                            end
                        if(ratio_running)
                            begin
                                if(ratio_ge) ratio_rem<=ratio_diff[38:0];
                                ratio_trial<=ratio_trial>>1;
                                ratio_q<=ratio_next;
                                ratio_bit<=ratio_bit>>1;
                                if(ratio_bit==1)
                                    begin
                                        ratio_running<=0;
                                        // No groups => 0%; trial == 0 at final bit iff denominator zero.
                                        latest_profile<={(ratio_trial==0 ? 10'd0 : {3'd0,ratio_next}),pending_profile};
                                    end
                            end
                    end
            end

        // Memory-domain window, independent of frame boundaries. A complete
        // snapshot uses the already validated Gray-pointer/Intel DCFIFO wrapper.
        // 2^24 cycles @110 MHz = 152.52 ms. A missed sample is dropped if full.
        // Split counters into halves to shorten carry chains at 110 MHz.
        localparam integer HALF_BITS=MEM_WINDOW_BITS/2;
        reg [MEM_WINDOW_BITS-1:0] mem_window;
        reg [MEM_WINDOW_BITS-1:0] mem_count [0:2];
        reg [2:0] mem_events_q;
        wire [29:0] mem_sample={mem_count[2][MEM_WINDOW_BITS-1-:10],
                                mem_count[1][MEM_WINDOW_BITS-1-:10],mem_count[0][MEM_WINDOW_BITS-1-:10]};
        wire [29:0] mem_sample_gpu;
        wire mem_sample_valid,mem_sample_ready;
        reg [29:0] mem_received;
        wire [16:0] mem_busy_percent = {7'd0,mem_received[9:0]}*17'd100+17'd512;
        wire [16:0] mem_wait_percent = {7'd0,mem_received[19:10]}*17'd100+17'd512;
        wire [16:0] mem_arb_percent = {7'd0,mem_received[29:20]}*17'd100+17'd512;
        integer mi;
        always @(posedge clk_mem or negedge rst_mem)
            begin
                if(!rst_mem)
                    begin
                        mem_window<=0; mem_events_q<=0;
                        for(mi=0;mi<3;mi=mi+1) mem_count[mi]<=0;
                    end
                else
                    begin
                        mem_events_q<=profile_mem_events;
                        mem_window[HALF_BITS-1:0]<=mem_window[HALF_BITS-1:0]+1'b1;
                        if(&mem_window[HALF_BITS-1:0])
                            mem_window[MEM_WINDOW_BITS-1:HALF_BITS]<=mem_window[MEM_WINDOW_BITS-1:HALF_BITS]+1'b1;
                        for(mi=0;mi<3;mi=mi+1)
                            if(&mem_window) mem_count[mi]<=0;
                            else if(mem_events_q[mi])
                                begin
                                    mem_count[mi][HALF_BITS-1:0]<=mem_count[mi][HALF_BITS-1:0]+1'b1;
                                    if(&mem_count[mi][HALF_BITS-1:0])
                                        mem_count[mi][MEM_WINDOW_BITS-1:HALF_BITS]<=mem_count[mi][MEM_WINDOW_BITS-1:HALF_BITS]+1'b1;
                                end
                    end
            end
        Async_FIFO #(.WIDTH(30),.AW(3)) u_profile_mem_fifo
            (
                .wr_clk(clk_mem),.rd_clk(clk),.rst_n(fifo_reset_n),
                .wr_valid(&mem_window && mem_sample_ready && rst_mem),.wr_ready(mem_sample_ready),.wr_data(mem_sample),
                .rd_valid(mem_sample_valid),.rd_ready(rst_n),.rd_data(mem_sample_gpu)
            );
        always @(posedge clk or negedge rst_n)
            begin
                if(!rst_n) mem_received<=0;
                else if(mem_sample_valid) mem_received<=mem_sample_gpu;
            end

        wire sec_tick = (sec_cycles == CLOCK_HZ-1);
        wire ms_tick = (ms_cycles == CYCLES_PER_MS-1);
        wire [9:0] swaps_next = frame_swapped && swaps_this_second < 10'd999
                                ? swaps_this_second + 10'd1 : swaps_this_second;

        always @(posedge clk or negedge rst_n)
            begin
                if (!rst_n)
                    begin
                        sec_cycles <= 0;
                        ms_cycles <= 0;
                        swaps_this_second <= 0;
                        ms_accumulator <= 0;
                        ms_latest <= 0;
                        rendering <= 0;
                        render_done_prev <= 0;
                        mailbox_data <= 170'd0;
                        mailbox_valid <= 0;
                    end
                else
                    begin
                        if(mailbox_valid && mailbox_ready) mailbox_valid<=0;
                        render_done_prev <= render_done;

                        if (sec_tick)
                            begin
                                sec_cycles <= 0;
                                swaps_this_second <= 0;
                                // Nao sobrescreve o snapshot enquanto a FIFO aplica backpressure.
                                if ((!mailbox_valid || mailbox_ready) && !ratio_running)
                                    begin
                                        mailbox_data <= {{3'd0,mem_arb_percent[16:10]}, {3'd0,mem_wait_percent[16:10]}, {3'd0,mem_busy_percent[16:10]}, latest_profile, swaps_next, ms_latest};
                                        mailbox_valid <= 1;
                                    end
                            end
                        else
                            begin
                                sec_cycles <= sec_cycles + 1'b1;
                                swaps_this_second <= swaps_next;
                            end

                        if (render_start)
                            begin
                                rendering <= 1'b1;
                                ms_cycles <= 0;
                                ms_accumulator <= 0;
                            end
                        else if (rendering)
                            begin
                                // ST_FRAME_DONE fica alto aguardando o swap;
                                // a medicao termina na PRIMEIRA borda.
                                if (render_done && !render_done_prev)
                                    begin
                                        rendering <= 1'b0;
                                        ms_latest <= ms_accumulator;
                                    end
                                else if (ms_tick)
                                    begin
                                        ms_cycles <= 0;
                                        if (ms_accumulator < 10'd999)
                                            ms_accumulator <= ms_accumulator + 1'b1;
                                    end
                                else
                                    ms_cycles <= ms_cycles + 1'b1;
                            end
                    end
            end
endmodule
