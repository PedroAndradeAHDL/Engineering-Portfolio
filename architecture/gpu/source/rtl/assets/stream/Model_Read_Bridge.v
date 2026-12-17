// CDC GPU30 <-> MEM60 para READ de recursos. Um pedido por vez no Model_DMA.
// As FIFOs foram validadas na linha V08, com clear sincronizado internamente.
module Model_Read_Bridge
#(parameter integer COMMON_FIFO_RESET=0)
(
    input clk_gpu, input clk_mem, input rst_gpu_n, input fifo_reset_n,
    input gpu_req_valid, output gpu_req_ready, input [19:0] gpu_req_addr,
    output gpu_rsp_valid, input gpu_rsp_ready, output [31:0] gpu_rsp_data,
    output mem_req_valid, input mem_req_ready, output [19:0] mem_req_addr,
    input mem_rsp_valid, output mem_rsp_ready, input [31:0] mem_rsp_data
);
    wire fifo_reset = COMMON_FIFO_RESET ? fifo_reset_n : rst_gpu_n;
    Async_FIFO #(.WIDTH(20),.AW(4)) u_requests
    (
        .wr_clk(clk_gpu),.rd_clk(clk_mem),.rst_n(fifo_reset),
        .wr_valid(gpu_req_valid),.wr_ready(gpu_req_ready),.wr_data(gpu_req_addr),
        .rd_valid(mem_req_valid),.rd_ready(mem_req_ready),.rd_data(mem_req_addr)
    );
    Async_FIFO #(.WIDTH(32),.AW(4)) u_responses
    (
        .wr_clk(clk_mem),.rd_clk(clk_gpu),.rst_n(fifo_reset),
        .wr_valid(mem_rsp_valid),.wr_ready(mem_rsp_ready),.wr_data(mem_rsp_data),
        .rd_valid(gpu_rsp_valid),.rd_ready(gpu_rsp_ready),.rd_data(gpu_rsp_data)
    );
endmodule
