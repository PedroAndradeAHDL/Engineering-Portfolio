`timescale 1ns/1ps
// Tempo em 20 Hz, amostrado exclusivamente no inicio do quadro.
// Cada modelo reinicia no instante zero; pausa por FPS nao altera a velocidade.
module Animation_Timer # (parameter integer TICK_CYCLES=2500000)
(
 input clk, rst_n,
 input [4:0] model_id,
 input clear_frame, frame_done,
 output reg [16:0] frame_tick,
 output reg frame_open
);
 localparam integer CW=(TICK_CYCLES<=1)?1:$clog2(TICK_CYCLES);
 reg [CW-1:0] counter;
 reg [16:0] tick;
 reg [4:0] last_model;
 reg [16:0] limit;
 always @(*)
 begin
  case(model_id)
   5'd21: limit=17'd71999;
   5'd22: limit=17'd39;
   5'd23: limit=17'd199;
   5'd24: limit=17'd159;
   default: limit=0;
  endcase
 end
 always @(posedge clk or negedge rst_n)
 begin
  if(!rst_n)
  begin
   counter<=0;tick<=0;frame_tick<=0;frame_open<=0;last_model<=0;
  end
  else if(model_id!=last_model)
  begin
   last_model<=model_id;counter<=0;tick<=0;frame_tick<=0;frame_open<=clear_frame;
  end
  else
  begin
   if(model_id>=21 && model_id<=24)
   begin
    if(counter==TICK_CYCLES-1)
    begin
     counter<=0;tick<=(tick==limit)?17'd0:tick+1'b1;
    end
    else counter<=counter+1'b1;
   end
   else begin counter<=0;tick<=0; end
   if(frame_done) frame_open<=0;
   if(clear_frame) begin frame_tick<=tick;frame_open<=1; end
  end
 end
endmodule
