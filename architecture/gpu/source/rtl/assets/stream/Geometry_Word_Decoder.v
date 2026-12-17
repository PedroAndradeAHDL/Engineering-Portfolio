`timescale 1ns/1ps
// V5.2.8: mesmo formato Q3.9/UV/normais/luz da V5.2.7.
// Somente logica combinacional e dois registradores de 224 bits no streamer.
module Geometry_Word_Decoder
(
    input [223:0] face_word,
    input [13:0] face_index,
    input [7:0] frame_index,
    input [4:0] model_select,
    output signed [31:0] v1x,v1y,v1z,
    output signed [31:0] v2x,v2y,v2z,
    output signed [31:0] v3x,v3y,v3z,
    output signed [31:0] u0,v0,u1,v1,u2,v2,
    output signed [31:0] normal_x,normal_y,normal_z,
    output [16:0] light_intensity
);
    wire [191:0] p = face_word[191:0];
    wire [4:0] phase = face_word[213:209];
    wire [4:0] anim_step = frame_index[4:0] + phase;
    wire signed [31:0] dy_anim = $signed({27'd0,anim_step}) * 32'sd1802;
    wire is_spark = model_select == 5'd2 && face_index >= 14'd56;
    function signed [31:0] q3_9_to_q16;
        input signed [11:0] x;
        begin q3_9_to_q16 = {{20{x[11]}},x} <<< 7; end
    endfunction
    function signed [31:0] q1_10_to_q16;
        input signed [11:0] x;
        begin q1_10_to_q16 = {{20{x[11]}},x} <<< 6; end
    endfunction
    assign v1x = q3_9_to_q16(p[191:180]);
    assign v1y = q3_9_to_q16(p[179:168]) + (is_spark ? dy_anim : 32'sd0);
    assign v1z = q3_9_to_q16(p[167:156]);
    assign v2x = q3_9_to_q16(p[155:144]);
    assign v2y = q3_9_to_q16(p[143:132]) + (is_spark ? dy_anim : 32'sd0);
    assign v2z = q3_9_to_q16(p[131:120]);
    assign v3x = q3_9_to_q16(p[119:108]);
    assign v3y = q3_9_to_q16(p[107:96]) + (is_spark ? dy_anim : 32'sd0);
    assign v3z = q3_9_to_q16(p[95:84]);
    assign u0 = {24'd0,p[83:76]} << 9;
    assign v0 = {24'd0,p[75:68]} << 9;
    assign u1 = {24'd0,p[67:60]} << 9;
    assign v1 = {24'd0,p[59:52]} << 9;
    assign u2 = {24'd0,p[51:44]} << 9;
    assign v2 = {24'd0,p[43:36]} << 9;
    assign normal_x = q1_10_to_q16(p[35:24]);
    assign normal_y = q1_10_to_q16(p[23:12]);
    assign normal_z = q1_10_to_q16(p[11:0]);
    assign light_intensity = face_word[208:192];
endmodule
