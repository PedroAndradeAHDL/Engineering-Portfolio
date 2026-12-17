`timescale 1ns/1ps
// One group per cycle when not stalled. Texture responses held by read enables.
module Pixel_Shader_Pipeline #(parameter integer LANES=8)(
    input clk,input rst,input group_valid,output group_ready,
    input [9:0] pixel_x,pixel_y,input [LANES-1:0] pixel_mask,
    input [32*LANES-1:0] pixel_u,pixel_v,input [16:0] light_intensity,
    output [LANES-1:0] tex_rd_en,output [14*LANES-1:0] tex_rd_addr,input [8*LANES-1:0] tex_rd_data,
    output fb_wr_en,input fb_wr_ready,output reg [16:0] fb_wr_addr,
    output reg [8*LANES-1:0] fb_wr_data,output reg [LANES-1:0] fb_wr_mask,output busy
);
    reg s1_valid,s2_valid;
    reg [16:0] s1_addr;
    reg [LANES-1:0] s1_mask;
    reg [16:0] s1_light;
    wire advance=!s2_valid || fb_wr_ready;
    wire accept=group_valid && group_ready && |pixel_mask;
    assign group_ready=advance;
    assign busy=s1_valid || s2_valid;
    assign fb_wr_en=s2_valid;
    assign tex_rd_en=accept ? pixel_mask : {LANES{1'b0}};
        function [7:0] shade_rgb332;
            input [7:0] rgb;
            input [16:0] light_q;
            reg [19:0] product_r;
            reg [19:0] product_g;
            reg [18:0] product_b;
            reg [2:0] red;
            reg [2:0] green;
            reg [1:0] blue;
                begin
                    product_r = rgb[7:5] * light_q;
                    product_g = rgb[4:2] * light_q;
                    product_b = rgb[1:0] * light_q;

                    red   = (product_r + 20'd32768) >> 16;
                    green = (product_g + 20'd32768) >> 16;
                    blue  = (product_b + 19'd32768) >> 16;

                    shade_rgb332 = {red, green, blue};
                end
        endfunction

        function [6:0] uv_to_texel;
            input signed [31:0] uv;
                begin
                    if (uv <= 32'sd0)
                        begin
                            uv_to_texel = 7'd0;
                        end
                    else if (uv >= 32'sh00010000)
                        begin
                            uv_to_texel = 7'd127;
                        end
                    else
                        begin
                            uv_to_texel = uv[15:9];
                        end
                end
        endfunction


    genvar i;
    generate for(i=0;i<LANES;i=i+1)
    begin : Gen_Lane
        assign tex_rd_addr[14*i+:14]={uv_to_texel($signed(pixel_v[32*i+:32])),uv_to_texel($signed(pixel_u[32*i+:32]))};
        always @(posedge clk or negedge rst)
        begin
            if(!rst) fb_wr_data[8*i+:8]<=0;
            else if(advance && s1_valid)
                fb_wr_data[8*i+:8]<=s1_mask[i]?shade_rgb332(tex_rd_data[8*i+:8],s1_light):8'd0;
        end
    end endgenerate
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            s1_valid<=0;s2_valid<=0;s1_addr<=0;s1_mask<=0;s1_light<=0;fb_wr_addr<=0;fb_wr_mask<=0;
        end
        else if(advance)
        begin
            s1_valid<=accept;s2_valid<=s1_valid;
            if(accept)
            begin
                s1_addr<=pixel_y*17'd200+(pixel_x>>2);
                s1_mask<=pixel_mask;
                s1_light <= (light_intensity > 17'h10000) ? 17'h10000 : light_intensity;
            end
            if(s1_valid)
            begin
                fb_wr_addr<=s1_addr;fb_wr_mask<=s1_mask;
            end
        end
    end
endmodule
