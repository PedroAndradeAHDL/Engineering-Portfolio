`timescale 1ns/1ps
// V5.4.2: entrega credito IDLE ao comando FENCE local do framebuffer.
// O arbiter exige e_req_valid para aceitar acessos FISICOS; o FENCE nao
// produz requisicao fisica, mas necessita mem_req_ready=1 para fechar o quadro.
// So liberar idle quando nenhum cliente pede barramento, boot concluiu e
// o controlador SSRAM terminou completamente a transacao anterior.
module SSRAM_Fence_Ready_Gate
(
    input boot_done_mem,
    input engine_req_valid_raw,
    input boot_req_valid,
    input dma_req_valid,
    input physical_req_ready,
    input arbiter_engine_ready,
    output engine_req_ready
);
    wire fence_idle_credit = boot_done_mem && !engine_req_valid_raw &&
                             !boot_req_valid && !dma_req_valid &&
                             physical_req_ready;
    assign engine_req_ready = arbiter_engine_ready || fence_idle_credit;
endmodule
