`timescale 1ns/1ps
module Framebuffer_Fence_TB;
    reg clk;
    reg rst_n;
    reg boot_done_mem;
    reg [55:0] cmd_data;
    reg cmd_valid;
    reg video_flush_async;
    wire cmd_ready;
    wire [31:0] pixel_data;
    wire pixel_valid;
    wire swap_ack_toggle, front_valid, protocol_fault;
    wire engine_valid, engine_valid_arb, engine_ready, arbiter_ready;
    wire engine_blocked, engine_write, engine_rsp_valid;
    wire [19:0] engine_addr;
    wire [31:0] engine_wdata,engine_rsp_data;
    wire [3:0] engine_be;
    wire physical_valid, physical_ready, physical_write,physical_rsp_valid;
    wire [19:0] physical_addr;
    wire [31:0] physical_wdata;
    wire [3:0] physical_be;
    wire [31:0] physical_rsp_data;
    reg inflight;
    integer writes_accepted;
    integer cycles;
    // Direct adapter corner cases (all simultaneous-request combinations).
    reg d_boot_done,d_engine_raw,d_boot_valid,d_dma_valid,d_physical_ready,d_arb_ready;
    wire d_engine_ready;
    SSRAM_Fence_Ready_Gate u_gate_truth
    (
        .boot_done_mem(d_boot_done), .engine_req_valid_raw(d_engine_raw),
        .boot_req_valid(d_boot_valid), .dma_req_valid(d_dma_valid),
        .physical_req_ready(d_physical_ready),
        .arbiter_engine_ready(d_arb_ready),.engine_req_ready(d_engine_ready)
    );
    always #5 clk=~clk;
    Boot_Engine_Gate u_mode_A
    (
        .mode(2'b00), .boot_done_mem(boot_done_mem),
        .words_copied(19'd0),.engine_valid(engine_valid),
        .engine_valid_to_arb(engine_valid_arb),.engine_blocked(engine_blocked)
    );
    SSRAM_Framebuffer_Engine u_framebuffer
    (
        .clk(clk),.rst(rst_n),
        .cmd_data(cmd_data),.cmd_valid(cmd_valid),.cmd_ready(cmd_ready),
        .pixel_data(pixel_data),.pixel_valid(pixel_valid),.pixel_ready(1'b1),
        .video_flush_async(video_flush_async),
        .swap_ack_toggle(swap_ack_toggle),.front_valid(front_valid),
        .mem_req_valid(engine_valid),.mem_req_ready(engine_ready),
        .mem_req_write(engine_write),.mem_req_addr(engine_addr),
        .mem_req_wdata(engine_wdata),.mem_req_byte_en(engine_be),
        .mem_rsp_valid(engine_rsp_valid),.mem_rsp_rdata(engine_rsp_data),
        .protocol_fault(protocol_fault)
    );
    SSRAM_Access_Arbiter u_arbiter
    (
        .clk(clk),.rst_n(rst_n),
        .e_req_valid(engine_valid_arb),.e_req_ready(arbiter_ready),
        .e_req_write(engine_write),.e_req_burst(1'b0),.e_req_addr(engine_addr),
        .e_req_wdata(engine_wdata),.e_req_byte_en(engine_be),
        .e_rsp_valid(engine_rsp_valid),.e_rsp_rdata(engine_rsp_data),
        .b_req_valid(1'b0),.b_req_ready(),.b_req_write(1'b0),
        .b_req_addr(20'd0),.b_req_wdata(32'd0),.b_rsp_valid(),.b_rsp_rdata(),
        .d_req_valid(1'b0),.d_req_ready(),.d_req_addr(20'd0),
        .d_rsp_valid(),.d_rsp_rdata(),
        .mem_req_valid(physical_valid),.mem_req_ready(physical_ready),
        .mem_req_write(physical_write),.mem_req_addr(physical_addr),
        .mem_req_wdata(physical_wdata),.mem_req_byte_en(physical_be),
        .mem_rsp_valid(physical_rsp_valid),.mem_rsp_rdata(physical_rsp_data)
    );
    SSRAM_Fence_Ready_Gate u_fence_ready
    (
        .boot_done_mem(boot_done_mem),
        .engine_req_valid_raw(engine_valid),
        .boot_req_valid(1'b0),.dma_req_valid(1'b0),
        .physical_req_ready(physical_ready),
        .arbiter_engine_ready(arbiter_ready),
        .engine_req_ready(engine_ready)
    );
    // Modelo de memoria: um ciclo de resposta apos cada transferencia fisica.
    assign physical_ready = !inflight;
    assign physical_rsp_valid = inflight;
    assign physical_rsp_data = 32'h12345678;
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            inflight<=0;
            writes_accepted<=0;
        end
        else
        begin
            inflight<=physical_valid && physical_ready;
            if (physical_valid && physical_ready && physical_write)
            begin
                $display("TRACE_V521_PHYSICAL_WRITE t=%0t addr=%05h wdata=%08h",$time,physical_addr,physical_wdata);
                if (writes_accepted >= 1)
                begin
                    $display("FAIL_DUPLICATE_WRITE count=%0d addr=%05h",writes_accepted+1,physical_addr);
                    $stop;
                end
                writes_accepted<=writes_accepted+1;
            end
            if (cmd_valid && cmd_ready)
                $display("TRACE_V521_CMD_ACCEPT t=%0t fence=%b bank=%b",$time,cmd_data[55],cmd_data[54]);
        end
    end
    initial
    begin
        clk=0;rst_n=0;boot_done_mem=0;cmd_data=0;
        cmd_valid=0;video_flush_async=0;
        d_boot_done=0;d_engine_raw=0;d_boot_valid=0;
        d_dma_valid=0;d_physical_ready=1;d_arb_ready=0;
        #1;
        if (d_engine_ready !== 1'b0) begin
            $display("FAIL_PREBOOT_FENCE_CREDIT");$stop;
        end
        d_boot_done=1; #1;
        if (d_engine_ready !== 1'b1) begin
            $display("FAIL_IDLE_FENCE_CREDIT");$stop;
        end
        d_engine_raw=1; #1;
        if (d_engine_ready !== 1'b0) begin
            $display("FAIL_MASKED_WRITE_FALSE_READY");$stop;
        end
        d_engine_raw=0;d_boot_valid=1; #1;
        if (d_engine_ready !== 1'b0) begin
            $display("FAIL_BOOT_PRIORITY");$stop;
        end
        d_boot_valid=0;d_dma_valid=1; #1;
        if (d_engine_ready !== 1'b0) begin
            $display("FAIL_DMA_PRIORITY");$stop;
        end
        d_dma_valid=0;d_physical_ready=0; #1;
        if (d_engine_ready !== 1'b0) begin
            $display("FAIL_PHY_BUSY");$stop;
        end
        d_arb_ready=1; #1;
        if (d_engine_ready !== 1'b1) begin
            $display("FAIL_ARB_ACCEPT");$stop;
        end
        // Real engine + arbiter. Uma escrita pendente com boot nao pode ser perdida.
        repeat(5) @(negedge clk);
        rst_n=1;
        @(negedge clk);
        cmd_valid=1;
        cmd_data={1'b0,1'b1,17'd17,32'hAABBCCDD,4'b1111,1'b0};
        repeat(4) @(negedge clk);
        if (engine_valid !== 1'b1 || engine_blocked !== 1'b1 ||
            engine_ready !== 1'b0 || writes_accepted != 0)
        begin
            $display("FAIL_BLOCKED_WRITE_LOST_OR_ACCEPTED");$stop;
        end
        // Aceite de valid/ready deve ser amostrado na BORDA ATIVA.
        // A versao anterior fazia polling em negedge e podia perder o
        // primeiro handshake quando boot_done_mem era liberado no mesmo
        // negedge, mantendo a escrita valida ate uma SEGUNDA aceitacao.
        boot_done_mem=1;
        cycles=0;
        begin : WAIT_WRITE_HANDSHAKE
            reg accepted;
            accepted=1'b0;
            while (!accepted && cycles<15)
            begin
                @(posedge clk);
                cycles=cycles+1;
                if (cmd_valid === 1'b1 && cmd_ready === 1'b1)
                    accepted=1'b1;
            end
            if (!accepted)
            begin
                $display("FAIL_WRITE_NOT_RELEASED cycles=%0d",cycles);
                $stop;
            end
        end
        // Em hardware a FIFO retira valid apos o handshake da borda acima.
        // No TB, desativar no negedge seguinte, antes da proxima borda.
        @(negedge clk);
        cmd_valid=0;
        if (writes_accepted !== 1)
        begin
            $display("FAIL_WRITE_HANDSHAKE_COUNT count=%0d",writes_accepted);
            $stop;
        end
        // Um ciclo de separacao antes de apresentar o proximo comando.
        @(negedge clk);
        cmd_data={1'b1,1'b1,17'd0,32'd0,4'd0,1'b0};
        cmd_valid=1;
        cycles=0;
        begin : WAIT_FENCE_HANDSHAKE
            reg accepted;
            accepted=1'b0;
            while (!accepted && cycles<20)
            begin
                @(posedge clk);
                cycles=cycles+1;
                if (cmd_valid === 1'b1 && cmd_ready === 1'b1)
                begin
                    if (engine_valid !== 1'b0 || physical_valid !== 1'b0)
                    begin
                        $display("FAIL_PHANTOM_FENCE_WRITE");
                        $stop;
                    end
                    accepted=1'b1;
                end
            end
            if (!accepted)
            begin
                $display("FAIL_FENCE_NOT_CONSUMED cycles=%0d",cycles);
                $stop;
            end
        end
        @(negedge clk);
        cmd_valid=0;
        if (writes_accepted !== 1)
        begin
            $display("FAIL_EXPECTED_ONE_WRITE count=%0d",writes_accepted);
            $stop;
        end
        if (front_valid !== 1'b0)
        begin
            $display("FAIL_FRONT_EARLY");$stop;
        end
        @(negedge clk);
        video_flush_async=1;
        repeat(12) @(negedge clk);
        video_flush_async=0;
        if (front_valid !== 1'b1 || swap_ack_toggle !== 1'b1)
        begin
            $display("FAIL_NO_FRAME_SWAP front=%b ack=%b",front_valid,swap_ack_toggle);$stop;
        end
        if (protocol_fault !== 1'b0)
        begin
            $display("FAIL_PROTOCOL_FAULT");$stop;
        end
        $display("PASS_FENCE_AND_SWAP blocked_write=preserved fence=consumed first_swap=1");
        $stop;
    end
    initial begin #20000;$display("FAIL_TIMEOUT");$stop;end
endmodule
