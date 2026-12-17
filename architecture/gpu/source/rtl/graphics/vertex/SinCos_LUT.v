// 1024 passos/revolucao: theta = fase * 360/1024 graus.
// Tabela ROM de 257 amplitudes (um quadrante), simetrias geram seno e cosseno.
// Saidas signed Q16.16. Valores exatos nos quatro pontos cardeais.
// enable solicita leitura; na borda de subida, sin_q/cos_q e valid sao registrados.
module SinCos_LUT (
    input clk,
    input rst, // reset assincrono ativo baixo
    input enable,
    input [9:0] theta,
    output reg signed [31:0] sin_q,
    output reg signed [31:0] cos_q,
    output reg valid
);
    function [16:0] sin_quarter;
        input [8:0] index;
        begin
            case (index)
                9'd0: sin_quarter = 17'd0;
                9'd1: sin_quarter = 17'd402;
                9'd2: sin_quarter = 17'd804;
                9'd3: sin_quarter = 17'd1206;
                9'd4: sin_quarter = 17'd1608;
                9'd5: sin_quarter = 17'd2010;
                9'd6: sin_quarter = 17'd2412;
                9'd7: sin_quarter = 17'd2814;
                9'd8: sin_quarter = 17'd3216;
                9'd9: sin_quarter = 17'd3617;
                9'd10: sin_quarter = 17'd4019;
                9'd11: sin_quarter = 17'd4420;
                9'd12: sin_quarter = 17'd4821;
                9'd13: sin_quarter = 17'd5222;
                9'd14: sin_quarter = 17'd5623;
                9'd15: sin_quarter = 17'd6023;
                9'd16: sin_quarter = 17'd6424;
                9'd17: sin_quarter = 17'd6824;
                9'd18: sin_quarter = 17'd7224;
                9'd19: sin_quarter = 17'd7623;
                9'd20: sin_quarter = 17'd8022;
                9'd21: sin_quarter = 17'd8421;
                9'd22: sin_quarter = 17'd8820;
                9'd23: sin_quarter = 17'd9218;
                9'd24: sin_quarter = 17'd9616;
                9'd25: sin_quarter = 17'd10014;
                9'd26: sin_quarter = 17'd10411;
                9'd27: sin_quarter = 17'd10808;
                9'd28: sin_quarter = 17'd11204;
                9'd29: sin_quarter = 17'd11600;
                9'd30: sin_quarter = 17'd11996;
                9'd31: sin_quarter = 17'd12391;
                9'd32: sin_quarter = 17'd12785;
                9'd33: sin_quarter = 17'd13180;
                9'd34: sin_quarter = 17'd13573;
                9'd35: sin_quarter = 17'd13966;
                9'd36: sin_quarter = 17'd14359;
                9'd37: sin_quarter = 17'd14751;
                9'd38: sin_quarter = 17'd15143;
                9'd39: sin_quarter = 17'd15534;
                9'd40: sin_quarter = 17'd15924;
                9'd41: sin_quarter = 17'd16314;
                9'd42: sin_quarter = 17'd16703;
                9'd43: sin_quarter = 17'd17091;
                9'd44: sin_quarter = 17'd17479;
                9'd45: sin_quarter = 17'd17867;
                9'd46: sin_quarter = 17'd18253;
                9'd47: sin_quarter = 17'd18639;
                9'd48: sin_quarter = 17'd19024;
                9'd49: sin_quarter = 17'd19409;
                9'd50: sin_quarter = 17'd19792;
                9'd51: sin_quarter = 17'd20175;
                9'd52: sin_quarter = 17'd20557;
                9'd53: sin_quarter = 17'd20939;
                9'd54: sin_quarter = 17'd21320;
                9'd55: sin_quarter = 17'd21699;
                9'd56: sin_quarter = 17'd22078;
                9'd57: sin_quarter = 17'd22457;
                9'd58: sin_quarter = 17'd22834;
                9'd59: sin_quarter = 17'd23210;
                9'd60: sin_quarter = 17'd23586;
                9'd61: sin_quarter = 17'd23961;
                9'd62: sin_quarter = 17'd24335;
                9'd63: sin_quarter = 17'd24708;
                9'd64: sin_quarter = 17'd25080;
                9'd65: sin_quarter = 17'd25451;
                9'd66: sin_quarter = 17'd25821;
                9'd67: sin_quarter = 17'd26190;
                9'd68: sin_quarter = 17'd26558;
                9'd69: sin_quarter = 17'd26925;
                9'd70: sin_quarter = 17'd27291;
                9'd71: sin_quarter = 17'd27656;
                9'd72: sin_quarter = 17'd28020;
                9'd73: sin_quarter = 17'd28383;
                9'd74: sin_quarter = 17'd28745;
                9'd75: sin_quarter = 17'd29106;
                9'd76: sin_quarter = 17'd29466;
                9'd77: sin_quarter = 17'd29824;
                9'd78: sin_quarter = 17'd30182;
                9'd79: sin_quarter = 17'd30538;
                9'd80: sin_quarter = 17'd30893;
                9'd81: sin_quarter = 17'd31248;
                9'd82: sin_quarter = 17'd31600;
                9'd83: sin_quarter = 17'd31952;
                9'd84: sin_quarter = 17'd32303;
                9'd85: sin_quarter = 17'd32652;
                9'd86: sin_quarter = 17'd33000;
                9'd87: sin_quarter = 17'd33347;
                9'd88: sin_quarter = 17'd33692;
                9'd89: sin_quarter = 17'd34037;
                9'd90: sin_quarter = 17'd34380;
                9'd91: sin_quarter = 17'd34721;
                9'd92: sin_quarter = 17'd35062;
                9'd93: sin_quarter = 17'd35401;
                9'd94: sin_quarter = 17'd35738;
                9'd95: sin_quarter = 17'd36075;
                9'd96: sin_quarter = 17'd36410;
                9'd97: sin_quarter = 17'd36744;
                9'd98: sin_quarter = 17'd37076;
                9'd99: sin_quarter = 17'd37407;
                9'd100: sin_quarter = 17'd37736;
                9'd101: sin_quarter = 17'd38064;
                9'd102: sin_quarter = 17'd38391;
                9'd103: sin_quarter = 17'd38716;
                9'd104: sin_quarter = 17'd39040;
                9'd105: sin_quarter = 17'd39362;
                9'd106: sin_quarter = 17'd39683;
                9'd107: sin_quarter = 17'd40002;
                9'd108: sin_quarter = 17'd40320;
                9'd109: sin_quarter = 17'd40636;
                9'd110: sin_quarter = 17'd40951;
                9'd111: sin_quarter = 17'd41264;
                9'd112: sin_quarter = 17'd41576;
                9'd113: sin_quarter = 17'd41886;
                9'd114: sin_quarter = 17'd42194;
                9'd115: sin_quarter = 17'd42501;
                9'd116: sin_quarter = 17'd42806;
                9'd117: sin_quarter = 17'd43110;
                9'd118: sin_quarter = 17'd43412;
                9'd119: sin_quarter = 17'd43713;
                9'd120: sin_quarter = 17'd44011;
                9'd121: sin_quarter = 17'd44308;
                9'd122: sin_quarter = 17'd44604;
                9'd123: sin_quarter = 17'd44898;
                9'd124: sin_quarter = 17'd45190;
                9'd125: sin_quarter = 17'd45480;
                9'd126: sin_quarter = 17'd45769;
                9'd127: sin_quarter = 17'd46056;
                9'd128: sin_quarter = 17'd46341;
                9'd129: sin_quarter = 17'd46624;
                9'd130: sin_quarter = 17'd46906;
                9'd131: sin_quarter = 17'd47186;
                9'd132: sin_quarter = 17'd47464;
                9'd133: sin_quarter = 17'd47741;
                9'd134: sin_quarter = 17'd48015;
                9'd135: sin_quarter = 17'd48288;
                9'd136: sin_quarter = 17'd48559;
                9'd137: sin_quarter = 17'd48828;
                9'd138: sin_quarter = 17'd49095;
                9'd139: sin_quarter = 17'd49361;
                9'd140: sin_quarter = 17'd49624;
                9'd141: sin_quarter = 17'd49886;
                9'd142: sin_quarter = 17'd50146;
                9'd143: sin_quarter = 17'd50404;
                9'd144: sin_quarter = 17'd50660;
                9'd145: sin_quarter = 17'd50914;
                9'd146: sin_quarter = 17'd51166;
                9'd147: sin_quarter = 17'd51417;
                9'd148: sin_quarter = 17'd51665;
                9'd149: sin_quarter = 17'd51911;
                9'd150: sin_quarter = 17'd52156;
                9'd151: sin_quarter = 17'd52398;
                9'd152: sin_quarter = 17'd52639;
                9'd153: sin_quarter = 17'd52878;
                9'd154: sin_quarter = 17'd53114;
                9'd155: sin_quarter = 17'd53349;
                9'd156: sin_quarter = 17'd53581;
                9'd157: sin_quarter = 17'd53812;
                9'd158: sin_quarter = 17'd54040;
                9'd159: sin_quarter = 17'd54267;
                9'd160: sin_quarter = 17'd54491;
                9'd161: sin_quarter = 17'd54714;
                9'd162: sin_quarter = 17'd54934;
                9'd163: sin_quarter = 17'd55152;
                9'd164: sin_quarter = 17'd55368;
                9'd165: sin_quarter = 17'd55582;
                9'd166: sin_quarter = 17'd55794;
                9'd167: sin_quarter = 17'd56004;
                9'd168: sin_quarter = 17'd56212;
                9'd169: sin_quarter = 17'd56418;
                9'd170: sin_quarter = 17'd56621;
                9'd171: sin_quarter = 17'd56823;
                9'd172: sin_quarter = 17'd57022;
                9'd173: sin_quarter = 17'd57219;
                9'd174: sin_quarter = 17'd57414;
                9'd175: sin_quarter = 17'd57607;
                9'd176: sin_quarter = 17'd57798;
                9'd177: sin_quarter = 17'd57986;
                9'd178: sin_quarter = 17'd58172;
                9'd179: sin_quarter = 17'd58356;
                9'd180: sin_quarter = 17'd58538;
                9'd181: sin_quarter = 17'd58718;
                9'd182: sin_quarter = 17'd58896;
                9'd183: sin_quarter = 17'd59071;
                9'd184: sin_quarter = 17'd59244;
                9'd185: sin_quarter = 17'd59415;
                9'd186: sin_quarter = 17'd59583;
                9'd187: sin_quarter = 17'd59750;
                9'd188: sin_quarter = 17'd59914;
                9'd189: sin_quarter = 17'd60075;
                9'd190: sin_quarter = 17'd60235;
                9'd191: sin_quarter = 17'd60392;
                9'd192: sin_quarter = 17'd60547;
                9'd193: sin_quarter = 17'd60700;
                9'd194: sin_quarter = 17'd60851;
                9'd195: sin_quarter = 17'd60999;
                9'd196: sin_quarter = 17'd61145;
                9'd197: sin_quarter = 17'd61288;
                9'd198: sin_quarter = 17'd61429;
                9'd199: sin_quarter = 17'd61568;
                9'd200: sin_quarter = 17'd61705;
                9'd201: sin_quarter = 17'd61839;
                9'd202: sin_quarter = 17'd61971;
                9'd203: sin_quarter = 17'd62101;
                9'd204: sin_quarter = 17'd62228;
                9'd205: sin_quarter = 17'd62353;
                9'd206: sin_quarter = 17'd62476;
                9'd207: sin_quarter = 17'd62596;
                9'd208: sin_quarter = 17'd62714;
                9'd209: sin_quarter = 17'd62830;
                9'd210: sin_quarter = 17'd62943;
                9'd211: sin_quarter = 17'd63054;
                9'd212: sin_quarter = 17'd63162;
                9'd213: sin_quarter = 17'd63268;
                9'd214: sin_quarter = 17'd63372;
                9'd215: sin_quarter = 17'd63473;
                9'd216: sin_quarter = 17'd63572;
                9'd217: sin_quarter = 17'd63668;
                9'd218: sin_quarter = 17'd63763;
                9'd219: sin_quarter = 17'd63854;
                9'd220: sin_quarter = 17'd63944;
                9'd221: sin_quarter = 17'd64031;
                9'd222: sin_quarter = 17'd64115;
                9'd223: sin_quarter = 17'd64197;
                9'd224: sin_quarter = 17'd64277;
                9'd225: sin_quarter = 17'd64354;
                9'd226: sin_quarter = 17'd64429;
                9'd227: sin_quarter = 17'd64501;
                9'd228: sin_quarter = 17'd64571;
                9'd229: sin_quarter = 17'd64639;
                9'd230: sin_quarter = 17'd64704;
                9'd231: sin_quarter = 17'd64766;
                9'd232: sin_quarter = 17'd64827;
                9'd233: sin_quarter = 17'd64884;
                9'd234: sin_quarter = 17'd64940;
                9'd235: sin_quarter = 17'd64993;
                9'd236: sin_quarter = 17'd65043;
                9'd237: sin_quarter = 17'd65091;
                9'd238: sin_quarter = 17'd65137;
                9'd239: sin_quarter = 17'd65180;
                9'd240: sin_quarter = 17'd65220;
                9'd241: sin_quarter = 17'd65259;
                9'd242: sin_quarter = 17'd65294;
                9'd243: sin_quarter = 17'd65328;
                9'd244: sin_quarter = 17'd65358;
                9'd245: sin_quarter = 17'd65387;
                9'd246: sin_quarter = 17'd65413;
                9'd247: sin_quarter = 17'd65436;
                9'd248: sin_quarter = 17'd65457;
                9'd249: sin_quarter = 17'd65476;
                9'd250: sin_quarter = 17'd65492;
                9'd251: sin_quarter = 17'd65505;
                9'd252: sin_quarter = 17'd65516;
                9'd253: sin_quarter = 17'd65525;
                9'd254: sin_quarter = 17'd65531;
                9'd255: sin_quarter = 17'd65535;
                9'd256: sin_quarter = 17'd65536;
                default: sin_quarter = 17'd0;
            endcase
        end
    endfunction

    wire [8:0] idx = {1'b0, theta[7:0]};
    wire [8:0] opposite_idx = 9'd256 - idx;
    wire signed [31:0] first = $signed({15'b0, sin_quarter(idx)});
    wire signed [31:0] opposite = $signed({15'b0, sin_quarter(opposite_idx)});
    reg signed [31:0] sin_next;
    reg signed [31:0] cos_next;

    always @(*) begin
        case (theta[9:8])
            2'd0: begin sin_next = first;     cos_next = opposite;  end
            2'd1: begin sin_next = opposite;  cos_next = -first;    end
            2'd2: begin sin_next = -first;    cos_next = -opposite; end
            default: begin sin_next = -opposite; cos_next = first;    end
        endcase
    end

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            sin_q <= 0;
            cos_q <= 0;
            valid <= 1'b0;
        end else begin
            valid <= enable;
            if (enable) begin
                sin_q <= sin_next;
                cos_q <= cos_next;
            end
        end
    end
endmodule
