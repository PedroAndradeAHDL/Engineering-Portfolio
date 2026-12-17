`timescale 1ns/1ps
// Overlay sincronizado com o MESMO pixel registrado pelo VGA_FIFO_Controller.
// Branco RGB332 (FF) sobre verde RGB332 (1C), no canto superior esquerdo.
// Os pixels da SSRAM continuam a ser consumidos normalmente.
// Snapshot ja no dominio VGA40 via FIFO; BCD congelado no VBlank.
module VGA_HUD
    #(
        parameter integer PANEL_X = 12,
        parameter integer PANEL_Y = 12
    )
    (
        input clk,
        input rst_n,
        input [10:0] pixel_x,
        input [9:0] pixel_y,
        input pixel_active,
        input [7:0] rgb_in,
        input hsync_in, input vsync_in,
        input [169:0] mailbox_data,
        input mailbox_valid,
        input profile_enable_async,
        output reg [7:0] rgb_out,
        output reg hsync_out, output reg vsync_out
    );
        localparam [7:0] WHITE = 8'hFF;
        localparam [7:0] GREEN = 8'h1C;
        localparam integer TEXT_X = PANEL_X + 8;
        localparam integer TEXT_ROW1_Y = PANEL_Y + 6;
        localparam integer TEXT_ROW2_Y = PANEL_Y + 26;

        reg [169:0] received_data;
        reg [179:0] profile_bcd;
        (* preserve, dont_merge, dont_retime, dont_replicate, altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
        reg profile_meta,profile_sync;
        reg profile_enabled;
        integer m;
        reg [11:0] fps_bcd, gpu_bcd;

        // FIFO garante dados coerentes; switch fisico tem sincronizador de dois FFs.
        always @(posedge clk or negedge rst_n)
            begin
                if (!rst_n)
                    begin
                        received_data <= 0;
                        profile_meta<=0;profile_sync<=0;profile_enabled<=0;profile_bcd<=0;
                        fps_bcd <= 0;
                        gpu_bcd <= 0;
                    end
                else
                    begin
                        profile_meta<=profile_enable_async;profile_sync<=profile_meta;
                        if(mailbox_valid) received_data<=mailbox_data;
                        // Latch das estatisticas somente no intervalo vertical.
                        if (pixel_x == 11'd0 && pixel_y == 10'd600)
                            begin
                                fps_bcd <= to_bcd3(received_data[19:10]);
                                gpu_bcd <= to_bcd3(received_data[9:0]);
                                profile_enabled<=profile_sync;
                                for(m=0;m<15;m=m+1) profile_bcd[12*m+:12]<=to_bcd3(received_data[20+10*m+:10]);
                            end
                    end
            end

        function [11:0] to_bcd3;
            input [9:0] binary_value;
            reg [11:0] bcd;
            integer k;
            begin
                bcd = 12'd0;
                for (k = 9; k >= 0; k = k - 1)
                    begin
                        if (bcd[3:0] >= 5) bcd[3:0] = bcd[3:0] + 4'd3;
                        if (bcd[7:4] >= 5) bcd[7:4] = bcd[7:4] + 4'd3;
                        if (bcd[11:8] >= 5) bcd[11:8] = bcd[11:8] + 4'd3;
                        bcd = {bcd[10:0], binary_value[k]};
                    end
                to_bcd3 = bcd;
            end
        endfunction

        // Retorna o byte de uma linha da fonte monocromatica 8x8.
        // Caractere 0 = espaco, 1..10 = digitos 0..9.
        // 11=F 12=P 13=S 14=G 15=U 16=':' 17=m 18=s.
        function [7:0] font_row;
            input [5:0] glyph;
            input [2:0] row;
            reg [63:0] bitmap;
            begin
                case (glyph)
                    5'd1:  bitmap=64'h3C666E7666663C00; // 0
                    5'd2:  bitmap=64'h1838181818187E00; // 1
                    5'd3:  bitmap=64'h3C66060C30607E00; // 2
                    5'd4:  bitmap=64'h3C66061C06663C00; // 3
                    5'd5:  bitmap=64'h0C1C3C6C7E0C0C00; // 4
                    5'd6:  bitmap=64'h7E607C0606663C00; // 5
                    5'd7:  bitmap=64'h1C30607C66663C00; // 6
                    5'd8:  bitmap=64'h7E66060C18181800; // 7
                    5'd9:  bitmap=64'h3C66663C66663C00; // 8
                    5'd10: bitmap=64'h3C66663E060C3800; // 9
                    5'd11: bitmap=64'h7E60607C60606000; // F
                    5'd12: bitmap=64'h7C66667C60606000; // P
                    5'd13: bitmap=64'h3C6660300C663C00; // S
                    5'd14: bitmap=64'h3C66606E66663C00; // G
                    5'd15: bitmap=64'h6666666666663C00; // U
                    5'd16: bitmap=64'h0018180000181800; // :
                    5'd17: bitmap=64'h00006C7E6A6A6A00; // m
                    5'd18: bitmap=64'h00003E603C067C00; // s
                    6'd19: bitmap=64'h3C66606060663C00;
                    6'd20: bitmap=64'h6060606060607E00;
                    6'd21: bitmap=64'h66666666663C1800;
                    6'd22: bitmap=64'h7E18181818181800;
                    6'd23: bitmap=64'h183C66667E666600;
                    6'd24: bitmap=64'h7C66667C786C6600;
                    6'd25: bitmap=64'h786C6666666C7800;
                    6'd26: bitmap=64'h7C66667C66667C00;
                    6'd27: bitmap=64'h3C66666666663C00;
                    6'd28: bitmap=64'h7E60607C60607E00;
                    6'd29: bitmap=64'h3C18181818183C00;
                    6'd30: bitmap=64'h6666767E6E666600;
                    6'd31: bitmap=64'h6363636B7F776300;
                    6'd32: bitmap=64'h0000000000181800;
                    6'd33: bitmap=64'h62660C1830664600;
                    6'd34: bitmap=64'h63777F6B63636300;
                    default: bitmap=64'd0;
                endcase
                font_row = bitmap[63 - (row*8) -: 8];
            end
        endfunction

        function [5:0] digit_glyph;
            input [3:0] d;
            begin
                digit_glyph = {1'b0,d} + 5'd1;
            end
        endfunction

        wire panel = pixel_active &&
                     pixel_x >= PANEL_X && pixel_x < PANEL_X+176 &&
                     pixel_y >= PANEL_Y && pixel_y < (profile_enabled ? PANEL_Y+296 : PANEL_Y+52);
        wire text_x = pixel_x >= TEXT_X && pixel_x < TEXT_X+160;
        wire text_line1 = pixel_y >= TEXT_ROW1_Y && pixel_y < TEXT_ROW1_Y+16;
        wire text_line2 = pixel_y >= TEXT_ROW2_Y && pixel_y < TEXT_ROW2_Y+16;
        wire profile_region=profile_enabled && pixel_y>=PANEL_Y+52 && pixel_y<PANEL_Y+292;
        wire [9:0] profile_y=pixel_y-(PANEL_Y+52);
        wire [3:0] profile_row=profile_y[7:4];
        reg [11:0] profile_number;
        reg [5:0] label0,label1;
        // Explicit mux, rather than an out-of-bounds variable part select.
        always @(*)
            begin
                profile_number=0; label0=0; label1=0;
                case(profile_row)
                    4'd0: begin profile_number=profile_bcd[0+:12]; label0=6'd19; label1=6'd20; end
                    4'd1: begin profile_number=profile_bcd[12+:12]; label0=6'd21; label1=6'd13; end
                    4'd2: begin profile_number=profile_bcd[24+:12]; label0=6'd22; label1=6'd13; end
                    4'd3: begin profile_number=profile_bcd[36+:12]; label0=6'd23; label1=6'd13; end
                    4'd4: begin profile_number=profile_bcd[48+:12]; label0=6'd24; label1=6'd13; end
                    4'd5: begin profile_number=profile_bcd[60+:12]; label0=6'd25; label1=6'd24; end
                    4'd6: begin profile_number=profile_bcd[72+:12]; label0=6'd11; label1=6'd26; end
                    4'd7: begin profile_number=profile_bcd[84+:12]; label0=6'd27; label1=6'd21; end
                    4'd8: begin profile_number=profile_bcd[96+:12]; label0=6'd14; label1=6'd28; end
                    4'd9: begin profile_number=profile_bcd[108+:12]; label0=6'd29; label1=6'd30; end
                    4'd10: begin profile_number=profile_bcd[120+:12]; label0=6'd21; label1=6'd26; end
                    4'd11: begin profile_number=profile_bcd[132+:12]; label0=6'd20; label1=6'd28; end
                    4'd12: begin profile_number=profile_bcd[144+:12]; label0=6'd34; label1=6'd26; end
                    4'd13: begin profile_number=profile_bcd[156+:12]; label0=6'd34; label1=6'd31; end
                    4'd14: begin profile_number=profile_bcd[168+:12]; label0=6'd34; label1=6'd23; end
                    default: begin profile_number=0;label0=0;label1=0;end
                endcase
            end
        wire text_region = panel && text_x && (text_line1 || text_line2 || profile_region);
        wire [10:0] local_x = pixel_x - TEXT_X;
        wire [9:0] local_y = profile_region ? profile_y : (text_line1 ? pixel_y - TEXT_ROW1_Y : pixel_y - TEXT_ROW2_Y);
        wire [3:0] char_idx = local_x[7:4];
        wire [2:0] glyph_x = local_x[3:1];
        wire [2:0] glyph_y = local_y[3:1];
        reg [5:0] glyph;
        always @(*)
            begin
                glyph = 5'd0;
                if (text_line1)
                    begin
                        case (char_idx)
                            4'd0: glyph = 5'd11; // F
                            4'd1: glyph = 5'd12; // P
                            4'd2: glyph = 5'd13; // S
                            4'd3: glyph = 5'd16; // :
                            4'd5: glyph = digit_glyph(fps_bcd[11:8]);
                            4'd6: glyph = digit_glyph(fps_bcd[7:4]);
                            4'd7: glyph = digit_glyph(fps_bcd[3:0]);
                            default: glyph = 5'd0;
                        endcase
                    end
                else if(profile_region)
                    begin
                        case(char_idx)
                            4'd0: glyph=label0;
                            4'd1: glyph=label1;
                            4'd2: glyph=6'd16;
                            4'd4: glyph=digit_glyph(profile_number[11:8]);
                            4'd5: glyph=digit_glyph(profile_number[7:4]);
                            4'd6: glyph=(profile_row<11) ? 6'd32 : digit_glyph(profile_number[3:0]);
                            4'd7: glyph=(profile_row<11) ? digit_glyph(profile_number[3:0]) : 6'd33;
                            4'd8: glyph=(profile_row<11) ? 6'd17 : 6'd0;
                            4'd9: glyph=(profile_row<11) ? 6'd18 : 6'd0;
                            default: glyph=0;
                        endcase
                    end
                else if (text_line2)
                    begin
                        case (char_idx)
                            4'd0: glyph = 5'd14; // G
                            4'd1: glyph = 5'd12; // P
                            4'd2: glyph = 5'd15; // U
                            4'd3: glyph = 5'd16; // :
                            4'd5: glyph = digit_glyph(gpu_bcd[11:8]);
                            4'd6: glyph = digit_glyph(gpu_bcd[7:4]);
                            4'd7: glyph = digit_glyph(gpu_bcd[3:0]);
                            4'd8: glyph = 5'd17; // m
                            4'd9: glyph = 5'd18; // s
                            default: glyph = 5'd0;
                        endcase
                    end
            end
        wire [7:0] bitmap_row = font_row(glyph, glyph_y);
        wire glyph_foreground = text_region && bitmap_row[7-glyph_x];
        // Pipeline de um pixel. RGB e sincronismos atrasados JUNTOS,
        // para isolar a ROM de caracteres do caminho ate o DAC 40MHz/180.
        // A FIFO e seus contadores continuam com a temporizacao original.
        always @(posedge clk or negedge rst_n)
            begin
                if (!rst_n)
                    begin
                        rgb_out <= 8'd0;
                        hsync_out <= 1'b1;
                        vsync_out <= 1'b1;
                    end
                else
                    begin
                        rgb_out <= panel ? (glyph_foreground ? WHITE : GREEN) : rgb_in;
                        hsync_out <= hsync_in;
                        vsync_out <= vsync_in;
                    end
            end
endmodule
