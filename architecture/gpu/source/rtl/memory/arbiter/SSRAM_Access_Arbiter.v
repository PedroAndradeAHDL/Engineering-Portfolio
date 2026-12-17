// MEM60: roteamento de tres clientes para o unico controlador SSRAM.
// Prioridade: BOOT (so no startup), VIDEO+FB (V08), DMA (modelo).
// Resposta da transacao encaminhada pelo OWNER registrado no aceite.
module SSRAM_Access_Arbiter
(
    input clk, input rst_n,
    input e_req_native, input [107:0] e_req_extra,
    input e_req_valid, output e_req_ready, input e_req_write, input e_req_burst,
    input [19:0] e_req_addr, input [31:0] e_req_wdata,
    input [3:0] e_req_byte_en, output e_rsp_valid, output [31:0] e_rsp_rdata,
    input b_req_valid, output b_req_ready,input b_req_write,
    input [19:0] b_req_addr,
    input [31:0] b_req_wdata,output b_rsp_valid,
    output [31:0] b_rsp_rdata,
    input d_req_valid, output d_req_ready, input [19:0] d_req_addr,
    output d_rsp_valid, output [31:0] d_rsp_rdata,
    output mem_req_native, output [107:0] mem_req_extra,
    output mem_req_valid, input mem_req_ready, output mem_req_write, output mem_req_burst,
    output [19:0] mem_req_addr,output [31:0] mem_req_wdata,
    output [3:0] mem_req_byte_en,
    input mem_rsp_valid, input [31:0] mem_rsp_rdata
);
    localparam OWNER_ENGINE = 2'd0, OWNER_BOOT = 2'd1, OWNER_DMA = 2'd2;
    reg [1:0] response_owner;
    wire [1:0] selected_owner = b_req_valid ? OWNER_BOOT :
                                e_req_valid ? OWNER_ENGINE : OWNER_DMA;
    assign mem_req_burst = (selected_owner==OWNER_DMA) || (selected_owner==OWNER_ENGINE && e_req_burst);
    assign mem_req_native = (selected_owner==OWNER_ENGINE) && e_req_native;
    assign mem_req_extra = e_req_extra; // meaningful only for native engine writes
    assign mem_req_valid = b_req_valid || e_req_valid || d_req_valid;
    assign mem_req_write = (selected_owner == OWNER_BOOT) ? b_req_write :
                           (selected_owner == OWNER_ENGINE) ? e_req_write : 1'b0;
    assign mem_req_addr = (selected_owner == OWNER_BOOT) ? b_req_addr :
                          (selected_owner == OWNER_ENGINE) ? e_req_addr : d_req_addr;
    assign mem_req_wdata = (selected_owner == OWNER_BOOT) ? b_req_wdata : e_req_wdata;
    assign mem_req_byte_en = (selected_owner == OWNER_BOOT) ? 4'b1111 :
                             (selected_owner == OWNER_ENGINE) ? e_req_byte_en : 4'b0000;
    assign e_req_ready = mem_req_ready && mem_req_valid && selected_owner == OWNER_ENGINE;
    assign b_req_ready = mem_req_ready && mem_req_valid && selected_owner == OWNER_BOOT;
    assign d_req_ready = mem_req_ready && mem_req_valid && selected_owner == OWNER_DMA;
    assign e_rsp_valid = mem_rsp_valid && response_owner == OWNER_ENGINE;
    assign e_rsp_rdata = mem_rsp_rdata;
    assign b_rsp_valid = mem_rsp_valid && response_owner == OWNER_BOOT;
    assign b_rsp_rdata = mem_rsp_rdata;
    assign d_rsp_valid = mem_rsp_valid && response_owner == OWNER_DMA;
    assign d_rsp_rdata = mem_rsp_rdata;
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
            response_owner <= OWNER_ENGINE;
        else if (mem_req_valid && mem_req_ready)
            response_owner <= selected_owner;
    end
endmodule
