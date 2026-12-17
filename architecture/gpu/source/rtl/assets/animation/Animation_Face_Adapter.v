`timescale 1ns/1ps
// Transformacao local independente do pipeline. Tres multiplicadores 12x9
// reutilizados por 12 componentes (3 vertices + normal). Q7 matriz, Q9 posicao.
// Uma face completa fica estavel ate mudar o indice. Legado: bypass combinacional.
module Animation_Face_Adapter
(
 input clk,rst_n,frame_open,
 input [4:0] model_id,
 input [13:0] face_index,
 input face_valid,
 input [223:0] face_word,
 input [127:0] face_pose,
 input face_pose_quad,
 output ready,
 output [223:0] transformed_word
);
 wire enabled=(model_id>=5'd21 && model_id<=5'd24 && face_word[223:214]!=0);
 reg [223:0] raw,result;
 reg [127:0] pose;
 reg valid;
 reg [13:0] saved_index;
 reg [4:0] saved_model;
 reg [2:0] state;
 localparam IDLE=3'd0, ISSUE=3'd1, SUM=3'd2, WRITE=3'd3, QUAD=3'd4;
 reg [1:0] vector_idx,row_idx;
 reg signed [11:0] x,y,z,tx;
 reg signed [8:0] a,b,c;
 reg signed [20:0] m0,m1,m2;
 reg signed [18:0] tr;
 reg signed [23:0] sum;
 wire signed [23:0] rounded=(sum+24'sd64)>>>7;
 wire [11:0] qout=(rounded > 24'sd2047) ? 12'h7ff : (rounded < -24'sd2048) ? 12'h800 : rounded[11:0];
 wire match=valid && saved_index==face_index && saved_model==model_id;
 assign ready=face_valid && (!enabled || (frame_open && match));
 assign transformed_word=enabled?result:face_word;
 function [47:0] color_uv;
  input [4:0] col;
  reg [7:0] u,v;
  begin u={1'b0,col[2:0],4'b1000};v={2'b00,col[4:3],4'b1000};color_uv={u,v,u,v,u,v};end
 endfunction
 function [11:0] quad_coord;
  input signed [11:0] center;
  input signed [7:0] k0,k1;
  input neg0,neg1;
  reg signed [12:0] v0,v1,s;
  begin
   v0={{5{k0[7]}},k0};v1={{5{k1[7]}},k1};
   s={center[11],center}+(neg0?-v0:v0)+(neg1?-v1:v1);
   quad_coord=(s > 13'sd2047) ? 12'h7ff : (s < -13'sd2048) ? 12'h800 : s[11:0];
  end
 endfunction
 wire [11:0] quad_z=face_pose[63:62]==0 ? -12'sd128 : face_pose[63:62]==1 ? -12'sd138 : -12'sd143;
 always @(*)
 begin
  case(vector_idx)
   0: begin x=raw[191:180];y=raw[179:168];z=raw[167:156];end
   1: begin x=raw[155:144];y=raw[143:132];z=raw[131:120];end
   2: begin x=raw[119:108];y=raw[107:96];z=raw[95:84];end
   default: begin x=raw[35:24];y=raw[23:12];z=raw[11:0];end
  endcase
  case(row_idx)
   0: begin a=pose[8:0];b=pose[17:9];c=pose[26:18];tx=pose[92:81];end
   1: begin a=pose[35:27];b=pose[44:36];c=pose[53:45];tx=pose[104:93];end
   default: begin a=pose[62:54];b=pose[71:63];c=pose[80:72];tx=pose[116:105];end
  endcase
  if(vector_idx==3) tx=0;
 end
 always @(posedge clk or negedge rst_n)
 begin
  if(!rst_n)
  begin
   raw<=0;result<=0;pose<=0;valid<=0;saved_index<=0;saved_model<=0;state<=IDLE;
   vector_idx<=0;row_idx<=0;m0<=0;m1<=0;m2<=0;tr<=0;sum<=0;
  end
  else if(!frame_open || model_id<21 || model_id>24)
  begin valid<=0;state<=IDLE;end
  else
  begin
   case(state)
    IDLE: if(face_valid && enabled && !match)
    begin
     saved_index<=face_index;saved_model<=model_id;valid<=0;raw<=face_word;pose<=face_pose;
     result<=face_word;vector_idx<=0;row_idx<=0;
     if(face_pose_quad)
     begin
      if(!face_pose[61]) begin result<={face_word[223:192],108'd0,face_word[83:0]};valid<=1;end
      else
      begin
       result[191:180]<=quad_coord(face_pose[11:0],face_pose[31:24],face_pose[39:32],face_word[191],face_word[179]);
       result[179:168]<=quad_coord(face_pose[23:12],face_pose[47:40],face_pose[55:48],face_word[191],face_word[179]);
       result[167:156]<=quad_z;
       result[155:144]<=quad_coord(face_pose[11:0],face_pose[31:24],face_pose[39:32],face_word[155],face_word[143]);
       result[143:132]<=quad_coord(face_pose[23:12],face_pose[47:40],face_pose[55:48],face_word[155],face_word[143]);
       result[131:120]<=quad_z;
       result[119:108]<=quad_coord(face_pose[11:0],face_pose[31:24],face_pose[39:32],face_word[119],face_word[107]);
       result[107:96]<=quad_coord(face_pose[23:12],face_pose[47:40],face_pose[55:48],face_word[119],face_word[107]);
       result[95:84]<=quad_z;result[83:36]<=color_uv(face_pose[60:56]);result[35:0]<={12'd0,12'd0,12'hc00};valid<=1;
      end
     end
     else if(!face_pose[117]) begin result<={face_word[223:192],108'd0,face_word[83:0]};valid<=1;end
     else
     begin
      if(face_pose[118])result[83:36]<=color_uv(face_pose[123:119]);
      state<=ISSUE;
     end
    end
    ISSUE:
    begin m0<=x*a;m1<=y*b;m2<=z*c;tr<={tx,7'd0};state<=SUM;end
    SUM:
    begin
     sum<={{3{m0[20]}},m0}+{{3{m1[20]}},m1}+{{3{m2[20]}},m2}+{{5{tr[18]}},tr};state<=WRITE;
    end
    WRITE:
    begin
     case({vector_idx,row_idx})
      4'b0000:result[191:180]<=qout;
      4'b0001:result[179:168]<=qout;
      4'b0010:result[167:156]<=qout;
      4'b0100:result[155:144]<=qout;
      4'b0101:result[143:132]<=qout;
      4'b0110:result[131:120]<=qout;
      4'b1000:result[119:108]<=qout;
      4'b1001:result[107:96]<=qout;
      4'b1010:result[95:84]<=qout;
      4'b1100:result[35:24]<=qout;
      4'b1101:result[23:12]<=qout;
      4'b1110:result[11:0]<=qout;
      default:begin end
     endcase
     if(row_idx==2)
     begin
      row_idx<=0;
      if(vector_idx==3)begin valid<=1;state<=IDLE;end
      else begin vector_idx<=vector_idx+1'b1;state<=ISSUE;end
     end
     else begin row_idx<=row_idx+1'b1;state<=ISSUE;end
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
