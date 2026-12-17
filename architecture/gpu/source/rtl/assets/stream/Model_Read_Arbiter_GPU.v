`timescale 1ns/1ps
// V5.2.8: dois produtores GPU30 compartilham a ponte CDC ja validada.
// DMA serial; geometria pode manter ate GEOM_WINDOW pedidos pendentes.
// Dono travado ate drenar todas as respostas, sem misturar DMA/geometria.
// DMA tem prioridade em IDLE; streaming pode ficar bloqueado sem perder req.
module Model_Read_Arbiter_GPU #(parameter integer GEOM_WINDOW=1)
(
    input clk,
    input rst_n,
    input dma_req_valid,
    output dma_req_ready,
    input [19:0] dma_req_addr,
    output dma_rsp_valid,
    output [31:0] dma_rsp_data,
    input geom_req_valid,
    output geom_req_ready,
    input [19:0] geom_req_addr,
    output geom_rsp_valid,
    output [31:0] geom_rsp_data,
    output bridge_req_valid,
    input bridge_req_ready,
    output [19:0] bridge_req_addr,
    input bridge_rsp_valid,
    input [31:0] bridge_rsp_data
);
    reg [4:0] pending;
    reg response_to_geom;
    wire idle = pending==0;
    wire choose_dma = idle && dma_req_valid;
    wire choose_geom = !dma_req_valid && geom_req_valid &&
                       (idle || response_to_geom) && pending<GEOM_WINDOW;
    assign bridge_req_valid = choose_dma || choose_geom;
    assign bridge_req_addr = choose_dma ? dma_req_addr : geom_req_addr;
    assign dma_req_ready = choose_dma && bridge_req_ready;
    assign geom_req_ready = choose_geom && bridge_req_ready;
    assign dma_rsp_valid = !idle && !response_to_geom && bridge_rsp_valid;
    assign geom_rsp_valid = !idle && response_to_geom && bridge_rsp_valid;
    assign dma_rsp_data = bridge_rsp_data;
    assign geom_rsp_data = bridge_rsp_data;
    wire issue = bridge_req_valid && bridge_req_ready;
    wire retire = !idle && bridge_rsp_valid;
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            pending <= 0;
            response_to_geom <= 1'b0;
        end
        else
        begin
            case ({issue,retire})
                2'b10: pending <= pending+1'b1;
                2'b01: pending <= pending-1'b1;
                default: pending <= pending;
            endcase
            if (idle && issue)
                response_to_geom <= choose_geom;
        end
    end
endmodule
