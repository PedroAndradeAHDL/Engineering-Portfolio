`timescale 1ns/1ps
// V5.4.1: pedido e resposta atomicos, um pedido pendente por cliente.
// Reset comum (assert assincrono); Async_FIFO libera cada dominio localmente.
module Memory_Request_CDC
#(parameter integer REQ_WIDTH=53, parameter integer RSP_WIDTH=32, parameter integer COMMON_FIFO_RESET=0)
(
    input slow_clk, input fast_clk, input rst_n, input fifo_reset_n,
    input slow_valid, output slow_ready, input [REQ_WIDTH-1:0] slow_request,
    output slow_rsp_valid, output [RSP_WIDTH-1:0] slow_response,
    output fast_valid, input fast_ready, output [REQ_WIDTH-1:0] fast_request,
    input fast_rsp_valid, input [RSP_WIDTH-1:0] fast_response
);
    wire fifo_reset = COMMON_FIFO_RESET ? fifo_reset_n : rst_n;
    reg outstanding;
    wire request_space, response_space, response_valid;
    assign slow_ready = request_space && !outstanding;
    assign slow_rsp_valid = response_valid && outstanding;
    always @(posedge slow_clk or negedge rst_n)
        begin
            if (!rst_n)
                outstanding <= 1'b0;
            else if (slow_valid && slow_ready)
                outstanding <= 1'b1;
            else if (slow_rsp_valid)
                outstanding <= 1'b0;
        end
    Async_FIFO #(.WIDTH(REQ_WIDTH),.AW(3)) u_request
        (
            .wr_clk(slow_clk),.rd_clk(fast_clk),.rst_n(fifo_reset),
            .wr_valid(slow_valid && !outstanding),.wr_ready(request_space),.wr_data(slow_request),
            .rd_valid(fast_valid),.rd_ready(fast_ready),.rd_data(fast_request)
        );
    Async_FIFO #(.WIDTH(RSP_WIDTH),.AW(3)) u_response
        (
            .wr_clk(fast_clk),.rd_clk(slow_clk),.rst_n(fifo_reset),
            .wr_valid(fast_rsp_valid),.wr_ready(response_space),.wr_data(fast_response),
            .rd_valid(response_valid),.rd_ready(outstanding),.rd_data(slow_response)
        );
    // Uma unica resposta em voo: nao pode encher a FIFO de resposta.
`ifndef FPGA_HARDWARE
    always @(posedge fast_clk)
        if (rst_n && fast_rsp_valid && !response_space)
            $fatal(1,"FAIL_V541 CDC response overflow");
`endif
endmodule
