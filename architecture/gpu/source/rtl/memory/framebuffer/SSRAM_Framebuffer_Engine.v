`timescale 1ns/1ps
// Dominio 100 MHz. Arbitra duas SSRAMs num barramento fisico compartilhado.
// Comandos de escrita chegam na ordem correta pela FIFO GPU->memoria.
// FENCE so conclui quando todos os WR anteriores terminaram fisicamente.
// No inicio do VBlank: para prefetch, espera controlador ocioso, troca
// front/back se existir FENCE e retorna ACK ao dominio GPU.
// Prefetch sequencial do banco FRONT alimenta FIFO 80->40.
// Nao assume canais U35/U46 independentes.
module SSRAM_Framebuffer_Engine
#(parameter integer WORDS=120000, parameter integer NATIVE_BURST=0)
(
    input clk, input rst,
    input cmd_native, input [107:0] cmd_extra,
    input [55:0] cmd_data, input cmd_valid, output cmd_ready,
    output [31:0] pixel_data, output pixel_valid, input pixel_ready,
    input video_flush_async,
    output video_flush_ack,
    (* preserve, dont_merge, dont_retime, dont_replicate *) output reg swap_ack_toggle,
    output reg front_valid,
    output mem_req_valid, input mem_req_ready, output mem_req_write, output mem_req_burst,
    output [19:0] mem_req_addr,
    output mem_req_native, output [107:0] mem_req_extra,
    output [31:0] mem_req_wdata, output [3:0] mem_req_byte_en,
    input mem_rsp_valid,input [31:0] mem_rsp_rdata,
    output reg protocol_fault
);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
    reg flush_meta;
    (* preserve *) reg flush_sync;
    reg flush_prev;
    reg restart_pending;
    reg pending_swap;
    (* preserve, dont_merge, dont_retime, dont_replicate *) reg front_bank;
    reg [16:0] fetch_addr;
    reg rsp_video;
    wire cmd_fence=cmd_data[55];
    wire cmd_bank=cmd_data[54];
    wire [16:0] cmd_addr=cmd_data[53:37];
    wire [31:0] cmd_wdata=cmd_data[36:5];
    wire [3:0] cmd_mask=cmd_data[4:1];
    wire flush_rise = flush_sync && !flush_prev;
    assign video_flush_ack = flush_sync && flush_prev && !restart_pending && !rsp_video;
    wire can_write = cmd_valid && !cmd_fence && !pending_swap;
    // Requisicoes SSRAM sao sequenciais (uma em voo). No ciclo em que
    // uma resposta de WRITE chega, req_ready ja pode estar ativo: oferecer
    // prioridade ao VIDEO evita starvation durante clears longos da GPU.
    // Mas NAO emitir novo READ no mesmo ciclo da resposta de READ anterior,
    // pois pixel_ready ainda nao incorpora a palavra que chega nesta borda.
    // Assim, no maximo uma palavra de VIDEO esta pendente de enfileiramento.
    // Nao fazer prefetch antes de existir um quadro frontal completo.
    wire can_video = front_valid && !(mem_rsp_valid && rsp_video) &&
                     !flush_sync && !restart_pending &&
                     (fetch_addr<WORDS) && pixel_ready;
    // Leitura de video prioritaria; backpressure via FIFO de dados.
    wire take_video = mem_req_ready && can_video;
    wire take_write = mem_req_ready && !can_video && can_write;
    wire take_fence = mem_req_ready && !can_video && cmd_valid && cmd_fence && !pending_swap;
    assign mem_req_valid = !flush_sync && !restart_pending &&
                           (can_video || can_write);
    assign mem_req_write = !can_video;
    assign mem_req_burst = can_video || (can_write && cmd_data[0]);
    assign mem_req_addr = can_video ? {front_bank,2'b00,fetch_addr} : {cmd_bank,2'b00,cmd_addr};
    assign mem_req_native = (NATIVE_BURST!=0) && !can_video && can_write && cmd_native;
    assign mem_req_extra = cmd_extra;
    assign mem_req_wdata = cmd_wdata;
    assign mem_req_byte_en = can_video ? 4'b0000 : cmd_mask;
    assign cmd_ready = (take_write || take_fence) && !flush_sync && !restart_pending;
    // Resposta do controlador: uma transacao por vez; tag permanece ate ACK.
    assign pixel_valid = mem_rsp_valid && rsp_video && !flush_sync && !restart_pending;
    assign pixel_data = mem_rsp_rdata;
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            flush_meta<=0;flush_sync<=0;flush_prev<=0;
            restart_pending<=0;pending_swap<=0;
            front_bank<=0;front_valid<=0;fetch_addr<=0;
            swap_ack_toggle<=0;rsp_video<=0;protocol_fault<=0;
        end
        else
        begin
            flush_meta<=video_flush_async;
            flush_sync<=flush_meta;
            flush_prev<=flush_sync;
            if(mem_rsp_valid)
            begin
                rsp_video<=0;
                if(rsp_video && !flush_sync && !restart_pending && !pixel_ready)
                    protocol_fault<=1;
            end
            if(flush_rise)
            begin
                restart_pending<=1;
                fetch_addr<=0;
            end
            // Recalcula front no VBlank, quando nenhum comando fisico esta em voo.
            if(restart_pending && !rsp_video && !mem_rsp_valid &&
               (mem_req_ready || (!front_valid && !pending_swap)))
            begin
                if(pending_swap)
                begin
                    front_bank<=~front_bank;
                    front_valid<=1;
                    pending_swap<=0;
                    swap_ack_toggle<=~swap_ack_toggle;
                end
                restart_pending<=0;
            end
            if(!flush_sync && !restart_pending && mem_req_ready)
            begin
                if(take_video)
                begin
                    fetch_addr<=fetch_addr+1'b1;
                    rsp_video<=1;
                end
                else if(take_write)
                begin
                    rsp_video<=0;
                    if(cmd_addr>=WORDS || cmd_bank==front_bank ||
                       (cmd_data[0] && (cmd_addr[1:0]!=0 || ((NATIVE_BURST==0 || !cmd_native) && cmd_mask!=4'hF) || {1'b0,cmd_addr}+18'd4>WORDS)))
                        protocol_fault<=1;
                end
                else if(take_fence)
                    pending_swap<=1;
            end
        end
    end
endmodule
