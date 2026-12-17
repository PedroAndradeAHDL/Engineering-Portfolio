`timescale 1ns/1ps
// LANES=4/8/16. Address is a group index, not a 32-bit framebuffer word.
// Each bank stores four Z9s for the same group. Total logical capacity 4.32 Mbit.
module Z_Buffer_Banked #(parameter integer LANES=8, parameter integer WORDS=480000/LANES)(
    input clk,input rst,input clear_start,output clear_busy,output clear_done,output ready,
    input rd_req,output rd_ready,input [16:0] rd_addr,output rd_rsp_valid,output [16*LANES-1:0] rd_data,output rd_error,
    input wr_req,output wr_ready,input [16:0] wr_addr,input [16*LANES-1:0] wr_data,input [LANES-1:0] wr_mask,
    output wr_rsp_valid,output wr_error
);
    localparam BANKS=LANES/4;
    wire [BANKS-1:0] c_busy,c_done,b_ready,r_ready,w_ready,r_valid,w_valid,r_error,w_error;
    assign clear_busy=|c_busy;assign clear_done=&c_done;assign ready=&b_ready;
    assign rd_ready=&r_ready;assign wr_ready=&w_ready;
    assign rd_rsp_valid=&r_valid;assign wr_rsp_valid=&w_valid;
    assign rd_error=|r_error;assign wr_error=|w_error;
    genvar i;
    generate for(i=0;i<BANKS;i=i+1)
    begin : Gen_Bank
        Z_Buffer_BRAM #(.WORDS(WORDS),.PARALLEL_RW(1)) u_bank
        (
            .clk(clk),.rst(rst),.clear_start(clear_start),.clear_busy(c_busy[i]),.clear_done(c_done[i]),.ready(b_ready[i]),
            .rd_req(rd_req),.rd_ready(r_ready[i]),.rd_addr(rd_addr),.rd_rsp_valid(r_valid[i]),.rd_data(rd_data[64*i+:64]),.rd_error(r_error[i]),
            .wr_req(wr_req),.wr_ready(w_ready[i]),.wr_addr(wr_addr),.wr_data(wr_data[64*i+:64]),.wr_mask(wr_mask[4*i+:4]),
            .wr_rsp_valid(w_valid[i]),.wr_error(w_error[i])
        );
    end endgenerate
endmodule
