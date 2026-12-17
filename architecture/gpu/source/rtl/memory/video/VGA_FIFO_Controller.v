`timescale 1ns/1ps
// VGA 800x600, 40MHz. Uma palavra RGB332 a cada quatro pixels ativos.
// No VBlank reinicializa FIFO de prefetch e solicita novo frame ao controlador.
// HS/VS tem a mesma latencia registrada do controlador V07.
module VGA_FIFO_Controller
(
    input clk, input rst,
    input [31:0] fifo_data, input fifo_valid, output fifo_ready,
    input front_valid_async,
    output vblank_start,
    output reg flush_request,
    input fifo_marker,
    output reg underflow,
    output hsync, output vsync, output [7:0] rgb332,
    output reg [10:0] pixel_x, output reg [9:0] pixel_y,
    output pixel_active
);
    localparam H_ACTIVE=800, H_TOTAL=1056,
               H_FRONT=40, H_SYNC=128,
               V_ACTIVE=600, V_TOTAL=628,
               V_FRONT=1, V_SYNC=4;
    reg [10:0] hc;
    reg [9:0] vc;
    reg [31:0] word_reg;
    reg active_d, hs_d, vs_d, valid_d;
    reg [1:0] lane_d;
    reg frame_active;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
    reg front_valid_meta;
    (* preserve *) reg front_valid_sync;
    wire active_now = (hc < H_ACTIVE) && (vc < V_ACTIVE);
    wire frame_start = (hc == 0) && (vc == 0);
    wire frame_ok = frame_start ? (front_valid_sync && fifo_valid && !fifo_marker && !flush_request) : frame_active;
    wire word_needed = active_now && hc[1:0]==0 && frame_ok && !flush_request;
    assign fifo_ready = fifo_valid && (flush_request || (word_needed && !fifo_marker));
    assign vblank_start = (hc==0 && vc==V_ACTIVE);
    assign pixel_active = active_d;
    assign hsync = hs_d;
    assign vsync = vs_d;
    assign rgb332 = active_d && valid_d ? word_reg[8*lane_d +:8] : 8'd0;
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            hc<=0; vc<=0; flush_request<=0;
            pixel_x<=0; pixel_y<=0;
            word_reg<=0;
            active_d<=0; hs_d<=1; vs_d<=1;valid_d<=0;lane_d<=0;
            frame_active<=0; underflow<=0;
            front_valid_meta<=0;front_valid_sync<=0;
        end
        else
        begin
            front_valid_meta <= front_valid_async;
            front_valid_sync <= front_valid_meta;
            if (frame_start) frame_active <= frame_ok;
            if (flush_request && fifo_valid && fifo_marker)
                flush_request <= 1'b0;
            else if (vblank_start)
                flush_request <= 1'b1;
            pixel_x<=hc; pixel_y<=vc;
            active_d<=active_now;
            lane_d<=hc[1:0];
            valid_d<=active_now && frame_ok;
            hs_d <= !((hc >= H_ACTIVE+H_FRONT) && (hc < H_ACTIVE+H_FRONT+H_SYNC));
            vs_d <= !((vc >= V_ACTIVE+V_FRONT) && (vc < V_ACTIVE+V_FRONT+V_SYNC));
            if (word_needed)
            begin
                if(fifo_valid && !fifo_marker && !flush_request) word_reg<=fifo_data;
                else
                begin
                    word_reg<=0;
                    underflow<=1;
                end
            end
            if (hc == H_TOTAL-1)
            begin
                hc<=0;
                if(vc==V_TOTAL-1) vc<=0;
                else vc<=vc+1'b1;
            end
            else hc<=hc+1'b1;
        end
    end
endmodule
