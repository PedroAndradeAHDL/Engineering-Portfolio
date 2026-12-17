`timescale 1ns/1ps
// Dominio GPU 30MHz: converte clear e escrita 4xRGB332 em comandos FIFO.
// O banco traseiro so muda apos ACK do dominio de memoria.
// Comando 56-bit: {fence,bank,addr[16:0],data[31:0],mask[3:0],burst4[0]}.
module Framebuffer_Write_Port
#(parameter integer WORDS=120000, parameter integer BURST_CLEAR=0, parameter integer PIXEL_LANES=4, parameter integer CMD_WIDTH=(PIXEL_LANES==16?164:(PIXEL_LANES==8?93:56)))
(
    input clk, input rst,
    input clear_start, output reg clear_busy, output reg clear_done,
    output ready,
    input wr_en, input [16:0] wr_addr, input [8*PIXEL_LANES-1:0] wr_data,
    input [PIXEL_LANES-1:0] wr_mask,
    input frame_complete,
    input swap_ack_toggle_async, output reg swap_ack_pulse,
    output fifo_wr_valid, input fifo_wr_ready, output [CMD_WIDTH-1:0] fifo_wr_data,
    output reg back_bank
);
    localparam [17:0] WORD_LIMIT = WORDS;
    reg [16:0] clear_addr;
    reg fence_sent;
    (* preserve, dont_merge, dont_retime, dont_replicate, altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
    reg ack_meta;
    (* preserve, dont_merge, dont_retime, dont_replicate *) reg ack_sync;
    reg ack_last;
    wire ack_edge = ack_sync ^ ack_last;
    wire send_clear = clear_busy;
    // Clear aligned groups of four words; tail words remain single accesses.
    wire clear_burst = (BURST_CLEAR != 0) && (clear_addr[1:0] == 0) &&
                       ({1'b0,clear_addr} + 18'd4 <= WORD_LIMIT);
    wire [17:0] clear_next = {1'b0,clear_addr} + (clear_burst ? 18'd4 : 18'd1);
    wire send_fence = !clear_busy && frame_complete && !fence_sent;
    wire send_pixel = !clear_busy && !frame_complete && wr_en;
    assign ready = rst && !clear_busy && !clear_start && !frame_complete && fifo_wr_ready;
    assign fifo_wr_valid = rst && (send_clear || send_fence || (send_pixel && ready));
    wire [55:0] pixel_cmd;
    wire [55:0] first_cmd = send_clear ? {1'b0,back_bank,clear_addr,32'h72727272,4'b1111,clear_burst} :
                           send_fence ? {1'b1,back_bank,17'd0,32'd0,4'd0,1'b0} : pixel_cmd;
    generate if(PIXEL_LANES==16)
    begin : Gen_Quad
        // Lower 56 bits keep the original command (base WORD address).
        // Upper three slots contain {RGB332 word, byte mask}. Mask zero
        // means absent. CLEAR/FENCE must not inherit any pixel slots.
        wire extra = send_pixel && !send_clear && !send_fence;
        assign pixel_cmd = {1'b0,back_bank,wr_addr,wr_data[31:0],wr_mask[3:0],1'b0};
        assign fifo_wr_data = {extra ? wr_data[127:96] : 32'd0, extra ? wr_mask[15:12] : 4'd0,
                               extra ? wr_data[95:64] : 32'd0, extra ? wr_mask[11:8] : 4'd0,
                               extra ? wr_data[63:32] : 32'd0, extra ? wr_mask[7:4] : 4'd0,
                               first_cmd};
    end
    else if(PIXEL_LANES==8)
    begin : Gen_Pair
        wire use_upper_only = (wr_mask[3:0]==0 && wr_mask[7:4]!=0);
        wire second = send_pixel && !send_clear && !send_fence && (|wr_mask[3:0]) && (|wr_mask[7:4]);
        assign pixel_cmd={1'b0,back_bank,(use_upper_only ? wr_addr+17'd1 : wr_addr),
                          (use_upper_only ? wr_data[63:32] : wr_data[31:0]),
                          (use_upper_only ? wr_mask[7:4] : wr_mask[3:0]),1'b0};
        assign fifo_wr_data={second,wr_data[63:32],wr_mask[7:4],first_cmd};
    end
    else
    begin : Gen_Single
        assign pixel_cmd={1'b0,back_bank,wr_addr,wr_data[31:0],wr_mask[3:0],1'b0};
        assign fifo_wr_data=first_cmd;
    end endgenerate
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            clear_busy <= 1'b0;
            clear_done <= 1'b0;
            clear_addr <= 0;
            fence_sent <= 1'b0;
            back_bank <= 1'b1;
            ack_meta <= 0; ack_sync <= 0; ack_last <= 0;
            swap_ack_pulse <= 0;
        end
        else
        begin
            ack_meta <= swap_ack_toggle_async;
            ack_sync <= ack_meta;
            ack_last <= ack_sync;
            swap_ack_pulse <= ack_edge;
            if (ack_edge) back_bank <= ~back_bank;
            clear_done <= 1'b0;
            if (!frame_complete) fence_sent <= 1'b0;
            if(clear_busy)
            begin
                if(fifo_wr_ready)
                begin
                    if(clear_next >= WORD_LIMIT)
                    begin
                        clear_busy <= 0;
                        clear_done <= 1;
                    end
                    else clear_addr <= clear_next[16:0];
                end
            end
            else if(clear_start)
            begin
                clear_busy <= 1;
                clear_addr <= 0;
            end
            else if(send_fence && fifo_wr_ready)
                fence_sent <= 1'b1;
        end
    end
endmodule
