`timescale 1ns/1ps
// Testa OS MODULOS ORIGINAIS Manager + DMA + Async_FIFO (modelo comportamental)
// em clocks separados. Injeta corrupcao ANTES e DEPOIS da FIFO e confere monitores locais.
// Isto NAO substitui o teste com a SSRAM fisica ou modelo de timing da FPGA.
module Model_DMA_Bridge_TB;
    reg clk_gpu = 1'b0;
    reg clk_mem = 1'b0;
    always #16.667 clk_gpu = ~clk_gpu;
    always #8.333 clk_mem = ~clk_mem;
    reg rst_n = 1'b0;
    reg boot_done = 1'b0;
    reg [4:0] selected_model = 4'd0;
    integer scenario = 0;
    reg [31:0] rom[0:768281];
    initial $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);

    wire dma_start,dma_done,dma_fault,dma_busy;
    wire [4:0] dma_model;
    wire model_ready,manager_busy,manager_fault;
    wire [13:0] loaded_faces;
    wire [19:0] geometry_base_word;
    wire gpu_req_valid,gpu_req_ready,gpu_rsp_valid;
    wire [19:0] gpu_req_addr;
    wire [31:0] gpu_rsp_before_injection;
    reg [19:0] gpu_pending_addr;
    wire [31:0] gpu_rsp_data = (scenario == 2 &&
                           gpu_pending_addr == 20'h20005) ?
                           32'hFFFFFFFF : gpu_rsp_before_injection;
    wire mem_req_valid,mem_req_ready,mem_rsp_valid,mem_rsp_ready;
    wire [19:0] mem_req_addr;
    wire [31:0] mem_rsp_data;
    wire geom_wr_en,tex_wr_en;
    wire [13:0] geom_wr_addr;
    wire [223:0] geom_wr_data;
    wire [11:0] tex_wr_addr;
    wire [31:0] tex_wr_data;
    integer gpu_reqs,gpu_rsps,mem_reqs,mem_rsps;
    reg [31:0] gpu_desc[0:3],mem_desc[0:3];
    integer gi,mi;
    integer geom_writes,tex_writes;

    Model_Manager u_manager
    (
        .clk(clk_gpu),.rst_n(rst_n),.boot_done_sync(boot_done),
        .boot_fault_sync(1'b0),.selected_model(selected_model),
        .dma_start(dma_start),.dma_model(dma_model),
        .dma_done(dma_done),.dma_fault(dma_fault),
        .model_ready(model_ready),.load_busy(manager_busy),.fault(manager_fault)
    );
    Model_DMA u_dma
    (.benchmark_mode(1'b0),.asset_words(20'd0),
        .clk(clk_gpu),.rst_n(rst_n),.start(dma_start),.model_id(dma_model),
        .read_req_valid(gpu_req_valid),.read_req_ready(gpu_req_ready),
        .read_req_addr(gpu_req_addr),.read_rsp_valid(gpu_rsp_valid),
        .read_rsp_data(gpu_rsp_data),
        .geom_wr_en(geom_wr_en),.geom_wr_addr(geom_wr_addr),
        .geom_wr_data(geom_wr_data),.tex_wr_en(tex_wr_en),
        .tex_wr_addr(tex_wr_addr),.tex_wr_data(tex_wr_data),
        .done(dma_done),.fault(dma_fault),.busy(dma_busy),
        .loaded_face_count(loaded_faces),
        .geometry_base_word(geometry_base_word)
    );
    Model_Read_Bridge u_bridge
    (
        .clk_gpu(clk_gpu),.clk_mem(clk_mem),.rst_gpu_n(rst_n),
        .gpu_req_valid(gpu_req_valid),.gpu_req_ready(gpu_req_ready),
        .gpu_req_addr(gpu_req_addr),.gpu_rsp_valid(gpu_rsp_valid),
        .gpu_rsp_ready(1'b1),.gpu_rsp_data(gpu_rsp_before_injection),
        .mem_req_valid(mem_req_valid),.mem_req_ready(mem_req_ready),
        .mem_req_addr(mem_req_addr),.mem_rsp_valid(mem_rsp_valid),
        .mem_rsp_ready(mem_rsp_ready),.mem_rsp_data(mem_rsp_data)
    );
    // Responde APENAS a um pedido por vez, mantendo valid ate o aceite.
    reg [1:0] mem_state;
    reg [19:0] mem_addr_saved;
    assign mem_req_ready = (mem_state == 2'd0);
    assign mem_rsp_valid = (mem_state == 2'd2);
    wire [19:0] rom_index = (mem_addr_saved < 20'h80000) ?
                                (mem_addr_saved - 20'h20000) :
                                (mem_addr_saved - 20'hA0000 + 20'h60000);
    assign mem_rsp_data = (scenario == 1 && mem_addr_saved == 20'h20005) ?
                          32'hFFFFFFFF : ((rom_index < 20'd768282) ?
                          rom[rom_index] : 32'hDEADBEEF);
    always @(posedge clk_mem or negedge rst_n)
    begin
        if (!rst_n)
        begin
            mem_state <= 2'd0;
            mem_addr_saved <= 20'd0;
        end
        else
        begin
            case (mem_state)
                2'd0: if (mem_req_valid && mem_req_ready)
                begin
                    mem_addr_saved <= mem_req_addr;
                    mem_state <= 2'd1;
                end
                2'd1: mem_state <= 2'd2;
                2'd2: if (mem_rsp_valid && mem_rsp_ready)
                    mem_state <= 2'd0;
                default: mem_state <= 2'd0;
            endcase
        end
    end
    always @(posedge clk_gpu or negedge rst_n)
    begin
        if (!rst_n)
        begin
            gpu_pending_addr <= 20'd0;
            geom_writes <= 0;
            tex_writes <= 0;
        end
        else
        begin
            if (gpu_req_valid && gpu_req_ready)
                gpu_pending_addr <= gpu_req_addr;
            if (geom_wr_en)
                geom_writes <= geom_writes + 1;
            if (tex_wr_en)
                tex_writes <= tex_writes + 1;
        end
    end
    // Monitores independentes dos dois dominios, sem sondas RTL historicas.
    always @(posedge clk_gpu or negedge rst_n)
    begin
        if (!rst_n)
        begin
            gpu_reqs <= 0;
            gpu_rsps <= 0;
            for (gi=0;gi<4;gi=gi+1) gpu_desc[gi] <= 32'd0;
        end
        else
        begin
            if (gpu_req_valid && gpu_req_ready) gpu_reqs <= gpu_reqs + 1;
            if (gpu_rsp_valid)
            begin
                gpu_rsps <= gpu_rsps + 1;
                if (gpu_pending_addr >= 20'h20004 && gpu_pending_addr <= 20'h20007)
                    gpu_desc[gpu_pending_addr-20'h20004] <= gpu_rsp_data;
            end
        end
    end
    always @(posedge clk_mem or negedge rst_n)
    begin
        if (!rst_n)
        begin
            mem_reqs <= 0;
            mem_rsps <= 0;
            for (mi=0;mi<4;mi=mi+1) mem_desc[mi] <= 32'd0;
        end
        else
        begin
            if (mem_req_valid && mem_req_ready) mem_reqs <= mem_reqs + 1;
            if (mem_rsp_valid && mem_rsp_ready)
            begin
                mem_rsps <= mem_rsps + 1;
                if (mem_addr_saved >= 20'h20004 && mem_addr_saved <= 20'h20007)
                    mem_desc[mem_addr_saved-20'h20004] <= mem_rsp_data;
            end
            // A fonte conserva valid e dados ate ready; stall nao e perda.
        end
    end
    task do_reset;
    begin
        rst_n = 1'b0;
        boot_done = 1'b0;
        repeat (15) @(negedge clk_gpu);
        rst_n = 1'b1;
        repeat (12) @(negedge clk_gpu);
        boot_done = 1'b1;
    end
    endtask
    task wait_result;
        integer k;
        reg completed;
    begin
        completed = 1'b0;
        begin : WAIT_LOOP
            for (k=0;k<160000;k=k+1)
            begin
                @(negedge clk_gpu);
                if (model_ready || manager_fault)
                begin
                    completed = 1'b1;
                    disable WAIT_LOOP;
                end
            end
        end
        if (!completed)
            $fatal(1,"FAIL_TIMEOUT scenario=%0d",scenario);
        repeat (5) @(negedge clk_gpu);
    end
    endtask
    task check_desc;
        input [1:0] field;
        input [31:0] expected_gpu;
        input [31:0] expected_mem;
    begin
        if (gpu_desc[field] !== expected_gpu || mem_desc[field] !== expected_mem)
            $fatal(1,"FAIL_DESCRIPTOR scenario=%0d field=%d gpu=%h/%h mem=%h/%h",
                   scenario,field,gpu_desc[field],expected_gpu,mem_desc[field],expected_mem);
    end
    endtask
    initial
    begin
        scenario = 0;
        selected_model = 4'd0;
        do_reset();
        wait_result();
        if (!model_ready || manager_fault || !dma_done && dma_busy)
            $fatal(1,"FAIL_NOMINAL_READY");
        if (loaded_faces !== 14'd6 || geom_writes != 0 || tex_writes != 4096)
            $fatal(1,"FAIL_NOMINAL_CACHE faces=%d geom=%d tex=%d",
                   loaded_faces,geom_writes,tex_writes);
        if (dma_model !== 5'd0 || gpu_reqs != 4100 || gpu_rsps != 4100 ||
            mem_reqs != 4100 || mem_rsps != 4100)
            $fatal(1,"FAIL_REQ_RSP_COUNTS gpu=%0d/%0d mem=%0d/%0d",gpu_reqs,gpu_rsps,mem_reqs,mem_rsps);
        if (rom[3] !== 32'd25 || rom[4] !== 32'h00000068)
            $fatal(1,"FAIL_ROM_CATALOG count=%h first_geometry=%h",rom[3],rom[4]);
        check_desc(2'd0,rom[4],rom[4]);
        if (geometry_base_word !== rom[4])
            $fatal(1,"FAIL_DMA_GEOMETRY_BASE got=%h expected=%h",geometry_base_word,rom[4]);
        check_desc(2'd1,32'h00000006,32'h00000006);
        check_desc(2'd2,rom[6],rom[6]);
        check_desc(2'd3,32'h00000000,32'h00000000);
        $display("PASS_NORMAL model=0 faces=6 req_rsp=4100 mem_gpu_match=1");

        // Corrupcao na fonte (antes da FIFO): ambos monitores devem ver FFFFFFFF.
        scenario = 1;
        do_reset();
        wait_result();
        if (!manager_fault || !dma_fault)
            $fatal(1,"FAIL_MEM_INJECTION_FAULT");
        check_desc(2'd1,32'hFFFFFFFF,32'hFFFFFFFF);
        if (geom_writes != 0 || tex_writes != 0)
            $fatal(1,"FAIL_MEM_INJECTION_WRITES");
        $display("PASS_CORRUPT_MEM descriptor1=FFFFFFFF");

        // Corrupcao apos a FIFO: MEM continua com 00000006, GPU recebe FFFFFFFF.
        scenario = 2;
        do_reset();
        wait_result();
        if (!manager_fault || !dma_fault)
            $fatal(1,"FAIL_GPU_INJECTION_FAULT");
        check_desc(2'd1,32'hFFFFFFFF,32'h00000006);
        if (geom_writes != 0 || tex_writes != 0)
            $fatal(1,"FAIL_GPU_INJECTION_WRITES");
        $display("PASS_CORRUPT_AFTER_FIFO gpu=FFFFFFFF mem=00000006");

        // ID invalido: falha antes de qualquer leitura SSRAM.
        scenario = 3;
        selected_model = 5'd25;
        do_reset();
        wait_result();
        if (!manager_fault || !dma_fault)
            $fatal(1,"FAIL_BAD_MODEL_FAULT");
        if (dma_model !== 5'd25 || gpu_reqs != 0 || gpu_rsps != 0 ||
            mem_reqs != 0 || mem_rsps != 0 || geom_writes != 0 || tex_writes != 0)
            $fatal(1,"FAIL_BAD_MODEL_REQUESTS_OR_WRITES");
        $display("PASS_BAD_MODEL model=25 no_reads=1");
        $display("PASS_DMA_BRIDGE_TESTS cases=4 geom_BRAM_writes=0");
        $stop;
    end
endmodule
