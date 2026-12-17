`timescale 1ns/1ps
// The input group stays stable until popped. For 8 lanes, bit 92 selects a
// second write, bits 91:60 contain its RGB332, bits 59:56 its mask.
// 4 lanes use the original 56-bit command without any extra latency.
module Framebuffer_Command_Serializer #(
    parameter integer PIXEL_LANES=4,
    parameter integer CMD_WIDTH=(PIXEL_LANES==16?164:(PIXEL_LANES==8?93:56)),
    parameter integer BUFFER_INPUT=(PIXEL_LANES==16),
    parameter integer NATIVE_BURST=0, parameter integer WORDS=120000
)(
    input clk,input rst,input in_valid,output in_ready,input [CMD_WIDTH-1:0] in_data,
    output out_valid,input out_ready,output [55:0] out_data,
    output out_native, output [107:0] out_extra
);
    wire head_valid,head_ready;
    wire [CMD_WIDTH-1:0] head_data;
    // V5.12.1: registered credit, no downstream combinational ready path
    // to the DCFIFO rdreq. Two entries sustain one group/cycle when streaming.
    // At full, a pop frees credit for the following cycle (not the same cycle).
    // Commands, including burst CLEAR and FENCE, are stored without decoding.
    generate if(BUFFER_INPUT!=0)
    begin : Gen_Input_Buffer
        (* preserve, dont_retime *) reg [1:0] count;
        (* dont_retime *) reg [CMD_WIDTH-1:0] head,tail;
        assign in_ready=(count!=2'd2);
        assign head_valid=(count!=2'd0);
        assign head_data=head;
        wire push=in_valid && in_ready;
        wire pop=head_valid && head_ready;
        always @(posedge clk or negedge rst)
        begin
            if(!rst)
            begin
                count<=2'd0;
                head<=0;
                tail<=0;
            end
            else
            begin
                case({push,pop})
                    2'b10:
                    begin
                        if(count==2'd0) head<=in_data;
                        else tail<=in_data;
                        count<=count+2'd1;
                    end
                    2'b01:
                    begin
                        if(count==2'd2) head<=tail;
                        count<=count-2'd1;
                    end
                    2'b11:
                    begin
                        // Simultaneous push/pop can only occur at count=1.
                        head<=in_data;
                    end
                    default: begin end
                endcase
            end
        end
    end
    else
    begin : Gen_Direct_Input
        assign in_ready=head_ready;
        assign head_valid=in_valid;
        assign head_data=in_data;
    end endgenerate

    generate if(PIXEL_LANES==16)
    begin : Gen_Quad
        // Advance only on handshake. Skip empty words without issuing an
        // SSRAM transaction. The buffered head stays resident until last word.
        reg [1:0] cursor;
        wire special = head_data[55] || head_data[0]; // FENCE or burst CLEAR
        wire [3:0] present = {|head_data[131:128], |head_data[95:92],
                              |head_data[59:56], |head_data[4:1]};
        // One aligned four-word burst, with disabled bytes for empty slots.
        wire multiple = (present[0] && |present[3:1]) || (present[1] && |present[3:2]) || (present[2] && present[3]);
        wire native_group = (NATIVE_BURST!=0) && !special && cursor==0 && multiple &&
                            head_data[38:37]==0 && head_data[53:37]<=WORDS-4;
        assign out_native = head_valid && native_group;
        assign out_extra = head_data[163:56];
        wire [3:0] pending = present & (4'b1111 << cursor);
        wire [1:0] selected = pending[0] ? 2'd0 : pending[1] ? 2'd1 :
                              pending[2] ? 2'd2 : 2'd3;
        wire [3:0] selected_bit = 4'b0001 << selected;
        wire last_word = ((pending & ~selected_bit) == 0);
        wire [16:0] addr = head_data[53:37] + {15'd0,selected};
        reg [35:0] payload;
        always @*
        begin
            case(selected)
                2'd0: payload = head_data[36:1];
                2'd1: payload = head_data[91:56];
                2'd2: payload = head_data[127:92];
                default: payload = head_data[163:128];
            endcase
        end
        assign out_data = special ? head_data[55:0] : native_group ? {head_data[55:1],1'b1} : {1'b0,head_data[54],addr,payload,1'b0};
        assign out_valid = head_valid && (special || |pending);
        assign head_ready = head_valid && ((special || native_group) ? out_ready :
                          (!(|pending) || (out_ready && last_word)));
        always @(posedge clk or negedge rst)
        begin
            if(!rst)
                cursor <= 2'd0;
            else if(head_valid && head_ready)
                cursor <= 2'd0;
            else if(out_valid && out_ready)
                cursor <= selected + 2'd1;
        end
    end
    else if(PIXEL_LANES==8)
    begin : Gen_Pair
        assign out_native=1'b0;
        assign out_extra=108'd0;
        reg second;
        wire has_second=head_data[92];
        wire [16:0] next_addr=head_data[53:37]+17'd1;
        assign out_valid=head_valid;
        assign out_data=second ? {1'b0,head_data[54],next_addr,head_data[91:60],head_data[59:56],1'b0} : head_data[55:0];
        assign head_ready=out_ready && (second || !has_second);
        always @(posedge clk or negedge rst)
        begin
            if(!rst) second<=0;
            else if(head_valid && out_ready) second<=has_second && !second;
        end
    end
    else
    begin : Gen_Single
        assign out_native=1'b0;
        assign out_extra=108'd0;
        assign out_valid=head_valid;
        assign head_ready=out_ready;
        assign out_data=head_data[55:0];
    end endgenerate
endmodule
