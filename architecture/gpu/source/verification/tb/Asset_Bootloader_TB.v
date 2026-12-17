`timescale 1ns/1ps
// Modelo comportamental Flash x16 / SSRAM duplo para a imagem COMPLETA.
// Le as 768282 palavras, verifica cada escrita/readback, o checksum do
// bootloader e a travessia exata U35->U46. Nao usa modelo eletrico da placa.
module Asset_Bootloader_TB;
    reg clk=0;
    always #5 clk=~clk;
    reg rst_n=0;
    wire flash_req_valid,flash_req_ready;
    wire [21:0] flash_req_addr;
    reg flash_rsp_valid=0;
    reg [15:0] flash_rsp_data=0;
    reg flash_pending=0;
    reg [21:0] flash_addr_held=0;
    wire boot_req_valid,boot_req_write,boot_req_ready;
    wire [19:0] boot_req_addr;
    wire [31:0] boot_req_wdata;
    reg boot_rsp_valid=0;
    reg [31:0] boot_rsp_rdata=0;
    reg mem_pending=0;
    reg [19:0] last_written_address=0;
    reg [31:0] last_written_data=0;
    reg [19:0] mem_addr_held=0;
    reg mem_was_write=0;
    wire done,fault;
    wire [3:0] code;
    wire [19:0] copied,fault_index;
    wire [19:0] fault_addr;
    wire [31:0] observed,expected_fault,actual_fault;
    integer writes=0,reads=0,flashes=0;
    reg [31:0] rom[0:768281];
    wire [19:0] flash_logical_index=(flash_addr_held-22'h080000)>>1;
    assign flash_req_ready=!flash_pending;
    assign boot_req_ready=!mem_pending;
    initial
    begin
        $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
        if (rom[0]!==32'h41555047 || rom[1]!==32'd768282 || rom[3]!==32'd25)
            $fatal(1,"V530 boot ROM header mismatch");
    end
    Asset_Bootloader dut
    (.benchmark_mode(1'b0),.boot_mode_valid(1'b1),
        .clk(clk),.rst_n(rst_n),
        .flash_req_valid(flash_req_valid),.flash_req_ready(flash_req_ready),
        .flash_req_addr(flash_req_addr),.flash_rsp_valid(flash_rsp_valid),
        .flash_rsp_data(flash_rsp_data),
        .boot_req_valid(boot_req_valid),.boot_req_write(boot_req_write),
        .boot_req_ready(boot_req_ready),.boot_req_addr(boot_req_addr),
        .boot_req_wdata(boot_req_wdata),.boot_rsp_valid(boot_rsp_valid),
        .boot_rsp_rdata(boot_rsp_rdata),
        .boot_done(done),.boot_fault(fault),.fault_code(code),
        .words_copied(copied),.flash_header_observed(observed),
        .fault_expected_data(expected_fault),.fault_actual_data(actual_fault),
        .fault_word_index(fault_index),.fault_ssram_addr(fault_addr)
    );
    function [19:0] physical;
        input integer idx;
        begin
            if (idx<393216) physical=20'h20000+idx;
            else physical=20'hA0000+idx-393216;
        end
    endfunction
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            flash_rsp_valid<=0;
            flash_rsp_data<=0;
            flash_pending<=0;
            flash_addr_held<=0;
            boot_rsp_valid<=0;
            boot_rsp_rdata<=0;
            mem_pending<=0;
            last_written_address<=0;
            last_written_data<=0;
            mem_addr_held<=0;
            mem_was_write<=0;
            writes<=0;
            reads<=0;
            flashes<=0;
        end
        else
        begin
            flash_rsp_valid<=0;
            boot_rsp_valid<=0;
            if (flash_req_valid && flash_req_ready)
            begin
                if (flash_req_addr < 22'h080000 ||
                    flash_req_addr >= 22'h080000 + 22'd1536564)
                    $fatal(1,"V529 flash address out of image");
                flash_addr_held<=flash_req_addr;
                flash_pending<=1;
                flashes<=flashes+1;
            end
            else if (flash_pending)
            begin
                flash_rsp_valid<=1;
                flash_rsp_data<=flash_addr_held[0] ?
                       rom[flash_logical_index][31:16] :
                       rom[flash_logical_index][15:0];
                flash_pending<=0;
            end
            if (boot_req_valid && boot_req_ready)
            begin
                if (!((boot_req_addr>=20'h20000 && boot_req_addr<=20'h7FFFF) ||
                      (boot_req_addr>=20'hA0000 && boot_req_addr<=20'hFFFFF)))
                    $fatal(1,"V530 boot wrote/read framebuffer address %h",boot_req_addr);
                mem_pending<=1;
                mem_was_write<=boot_req_write;
                mem_addr_held<=boot_req_addr;
                if (boot_req_write)
                begin
                    if (boot_req_addr!==physical(writes) ||
                        boot_req_wdata!==rom[writes])
                        $fatal(1,"V530 boot write wrong word %0d physical=%h",writes,boot_req_addr);
                    last_written_address<=boot_req_addr;
                    last_written_data<=boot_req_wdata;
                    writes<=writes+1;
                end
                else
                begin
                    if (boot_req_addr!==physical(reads) ||
                        boot_req_addr!==last_written_address)
                        $fatal(1,"V530 boot readback wrong address word=%0d",reads);
                    reads<=reads+1;
                end
            end
            else if(mem_pending)
            begin
                boot_rsp_valid<=1;
                boot_rsp_rdata<=mem_was_write ? 32'd0 : last_written_data;
                mem_pending<=0;
            end
        end
    end
    initial
    begin
        repeat(8) @(negedge clk);rst_n=1;
        wait(done || fault);
        if(fault || !done || code!==0 || copied!==20'd768282 ||
           writes!=768282 || reads!=768282 || flashes!=1536564)
            $fatal(1,"V530 boot result fault=%b code=%d copied=%d writes=%d reads=%d flashes=%d",
                  fault,code,copied,writes,reads,flashes);
        $display("PASS_BOOT_25_MODELS words=768282 boundary=OK checksum=OK");
        $stop;
    end
    initial
    begin
        #400000000;
        $fatal(1,"V530 boot timeout");
    end
endmodule
