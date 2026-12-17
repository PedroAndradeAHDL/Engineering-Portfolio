`timescale 1ns/1ps
module Boot_Engine_Gate_TB;
    reg clk;
    reg rst_n;
    reg [1:0] mode;
    reg boot_done_mem;
    reg [19:0] words_copied;
    reg engine_valid;
    wire engine_valid_to_arb;
    wire engine_blocked;
    Boot_Engine_Gate dut_gate
    (
        .mode(mode), .boot_done_mem(boot_done_mem),
        .words_copied(words_copied),.engine_valid(engine_valid),
        .engine_valid_to_arb(engine_valid_to_arb),
        .engine_blocked(engine_blocked)
    );
    reg boot_valid, boot_write, dma_valid;
    reg [19:0] boot_addr, engine_addr, dma_addr;
    reg [31:0] boot_wdata, engine_wdata;
    reg mem_ready, mem_rsp_valid;
    reg [31:0] mem_rsp_rdata;
    wire boot_ready, engine_ready, dma_ready;
    wire boot_rsp_valid,engine_rsp_valid,dma_rsp_valid;
    wire [31:0] boot_rsp_data,engine_rsp_data,dma_rsp_data;
    wire mem_valid,mem_write,mem_burst;
    wire [19:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0] mem_byte_en;
    SSRAM_Access_Arbiter dut_arbiter
    (
        .clk(clk),.rst_n(rst_n),
        .e_req_valid(engine_valid_to_arb),.e_req_ready(engine_ready),
        .e_req_write(1'b0),.e_req_burst(1'b1),.e_req_addr(engine_addr),
        .e_req_wdata(engine_wdata),.e_req_byte_en(4'b0000),
        .e_rsp_valid(engine_rsp_valid),.e_rsp_rdata(engine_rsp_data),
        .b_req_valid(boot_valid),.b_req_ready(boot_ready),
        .b_req_write(boot_write),.b_req_addr(boot_addr),
        .b_req_wdata(boot_wdata),
        .b_rsp_valid(boot_rsp_valid),.b_rsp_rdata(boot_rsp_data),
        .d_req_valid(dma_valid),.d_req_ready(dma_ready),
        .d_req_addr(dma_addr),.d_rsp_valid(dma_rsp_valid),.d_rsp_rdata(dma_rsp_data),
        .mem_req_valid(mem_valid),.mem_req_ready(mem_ready),
        .mem_req_write(mem_write),.mem_req_burst(mem_burst),.mem_req_addr(mem_addr),
        .mem_req_wdata(mem_wdata),.mem_req_byte_en(mem_byte_en),
        .mem_rsp_valid(mem_rsp_valid),.mem_rsp_rdata(mem_rsp_rdata)
    );
    always #5 clk=~clk;
    task check;
        input cond;
        input [255:0] label;
        begin
            if (cond !== 1'b1)
            begin
                $display("FAIL_V5 label=%0s mode=%b words=%0d done=%b engine=%b arb=%b bootready=%b",label,mode,words_copied,boot_done_mem,engine_valid,engine_valid_to_arb,boot_ready);
                $stop;
            end
        end
    endtask
    initial
    begin
        clk=0;rst_n=0;mode=0;boot_done_mem=0;words_copied=0;engine_valid=1;
        boot_valid=1;boot_write=1;dma_valid=1;
        boot_addr=20'h201C0; engine_addr=20'h01010; dma_addr=20'h23456;
        boot_wdata=32'h0000080F;engine_wdata=32'h76543210;
        mem_ready=1;mem_rsp_valid=0;mem_rsp_rdata=32'hCAFE1234;
        #13;rst_n=1;
        // A: original engine pending, not visible until boot completion.
        #1;check(engine_valid_to_arb==0 && engine_blocked==1,"A_BLOCK");
        check(boot_ready==1 && engine_ready==0 && mem_addr==boot_addr && !mem_burst,"A_BOOT_PRIORITY");
        words_copied=19'd26026; #1;
        check(engine_valid_to_arb==0,"A_STILL_HOLDS_UNTIL_DONE");
        boot_done_mem=1; #1;
        check(engine_valid_to_arb==1 && engine_blocked==0,"A_RELEASES");
        // B: unaltered engine behavior, boot has priority while both request.
        mode=2'b01;boot_done_mem=0;words_copied=0;#1;
        check(engine_valid_to_arb==1 && boot_ready==1 && engine_ready==0,"B_BOOT_PRIORITY");
        boot_valid=0; #1;
        check(engine_ready==1 && mem_addr==engine_addr && mem_write==0 && mem_burst,"B_ENGINE_DIRECT");
        // Engine response tagged to owner.
        @(posedge clk); #1;
        mem_rsp_valid=1; #1;
        check(engine_rsp_valid==1 && boot_rsp_valid==0 && dma_rsp_valid==0,"B_ENGINE_OWNER");
        mem_rsp_valid=0;
        // C: engine held until word 512.
        mode=2'b10;words_copied=19'd511; #1;
        check(engine_valid_to_arb==0 && engine_blocked==1,"C_511_BLOCK");
        words_copied=19'd512; #1;
        check(engine_valid_to_arb==1 && engine_ready==1,"C_512_RELEASE");
        // D: engine held until word 448.
        mode=2'b11;words_copied=19'd447;#1;
        check(engine_valid_to_arb==0 && engine_blocked==1,"D_447_BLOCK");
        words_copied=19'd448;#1;
        check(engine_valid_to_arb==1 && engine_ready==1,"D_448_RELEASE");
        // No engine work: the gate must never create a phantom request.
        engine_valid=0;#1;
        check(dma_ready && mem_burst && !mem_write && mem_addr==dma_addr,"DMA_BURST");
        dma_valid=0;#1;
        check(engine_valid_to_arb==0 && engine_blocked==0 && mem_valid==0,"NO_PHANTOM_REQUEST");
        $display("PASS_GATE_AND_ARBITER modes=4 thresholds=448,512 response_owner=ok");
        $stop;
    end
    initial begin #20000;$display("FAIL_TIMEOUT");$stop;end
endmodule
