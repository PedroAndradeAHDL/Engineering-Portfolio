`timescale 1ns/1ps
// Catalogo de tracks: somente enderecos/periodos, nao armazena poses em M9K.
// Calculado somente na troca de grupo; aritmetica serial.
module Animation_Track_Address
(
 input clk,rst_n,start,
 input [4:0] model_id,input [9:0] group_id,input [16:0] tick,
 output reg valid, output reg [19:0] addr, output reg quad_mode,
 output reg fault
);
 reg [19:0] base_addr;
 reg [16:0] period;
 reg [1:0] mode;
 reg [31:0] hand_step,hand_initial;
 always @(*)
 begin
  base_addr=0;period=0;mode=0;hand_step=0;hand_initial=0;
  case({model_id,group_id})
15'd21505: begin base_addr=20'd707962; period=17'd240; mode=2'd0; end
15'd21506: begin base_addr=20'd708922; period=17'd160; mode=2'd0; end
15'd21507: begin base_addr=20'd709562; period=17'd200; mode=2'd0; end
15'd21508: begin base_addr=20'd710362; period=17'd120; mode=2'd0; end
15'd21509: begin hand_step=32'd59652; hand_initial=32'd3758096384; base_addr=20'd703866; mode=2'd3; end
15'd21510: begin hand_step=32'd715828; hand_initial=32'd954437177; base_addr=20'd703866; mode=2'd3; end
15'd21511: begin hand_step=32'd42949673; hand_initial=32'd0; base_addr=20'd703866; mode=2'd3; end
15'd21512: begin base_addr=20'd710842; period=17'd20; mode=2'd0; end
15'd21513: begin base_addr=20'd710922; period=17'd20; mode=2'd0; end
15'd22529: begin base_addr=20'd711002; period=17'd0; mode=2'd0; end
15'd22530: begin base_addr=20'd711162; period=17'd0; mode=2'd0; end
15'd22531: begin base_addr=20'd711322; period=17'd0; mode=2'd0; end
15'd22532: begin base_addr=20'd711482; period=17'd0; mode=2'd0; end
15'd22533: begin base_addr=20'd711642; period=17'd0; mode=2'd0; end
15'd22534: begin base_addr=20'd711802; period=17'd0; mode=2'd0; end
15'd22535: begin base_addr=20'd711962; period=17'd0; mode=2'd0; end
15'd22536: begin base_addr=20'd712122; period=17'd0; mode=2'd0; end
15'd22537: begin base_addr=20'd712282; period=17'd0; mode=2'd0; end
15'd22538: begin base_addr=20'd712442; period=17'd0; mode=2'd0; end
15'd22539: begin base_addr=20'd712602; period=17'd0; mode=2'd0; end
15'd22540: begin base_addr=20'd712762; period=17'd0; mode=2'd0; end
15'd22541: begin base_addr=20'd712922; period=17'd0; mode=2'd0; end
15'd22542: begin base_addr=20'd713082; period=17'd0; mode=2'd0; end
15'd22543: begin base_addr=20'd713242; period=17'd0; mode=2'd0; end
15'd22544: begin base_addr=20'd713402; period=17'd0; mode=2'd0; end
15'd22545: begin base_addr=20'd713562; period=17'd0; mode=2'd0; end
15'd22546: begin base_addr=20'd713722; period=17'd0; mode=2'd0; end
15'd22547: begin base_addr=20'd713882; period=17'd0; mode=2'd0; end
15'd22548: begin base_addr=20'd714042; period=17'd0; mode=2'd0; end
15'd22549: begin base_addr=20'd714202; period=17'd0; mode=2'd0; end
15'd22550: begin base_addr=20'd714362; period=17'd0; mode=2'd0; end
15'd22551: begin base_addr=20'd714522; period=17'd0; mode=2'd0; end
15'd22552: begin base_addr=20'd714682; period=17'd0; mode=2'd0; end
15'd22553: begin base_addr=20'd714842; period=17'd0; mode=2'd0; end
15'd22554: begin base_addr=20'd715002; period=17'd0; mode=2'd0; end
15'd22555: begin base_addr=20'd715162; period=17'd0; mode=2'd0; end
15'd22556: begin base_addr=20'd715322; period=17'd0; mode=2'd0; end
15'd22557: begin base_addr=20'd715482; period=17'd0; mode=2'd0; end
15'd22558: begin base_addr=20'd715642; period=17'd0; mode=2'd0; end
15'd22559: begin base_addr=20'd715802; period=17'd0; mode=2'd0; end
15'd22560: begin base_addr=20'd715962; period=17'd0; mode=2'd0; end
15'd22561: begin base_addr=20'd716122; period=17'd0; mode=2'd0; end
15'd22562: begin base_addr=20'd716282; period=17'd0; mode=2'd0; end
15'd22563: begin base_addr=20'd716442; period=17'd0; mode=2'd0; end
15'd22564: begin base_addr=20'd716602; period=17'd0; mode=2'd0; end
15'd23553: begin base_addr=20'd716762; period=17'd0; mode=2'd0; end
15'd23554: begin base_addr=20'd717562; period=17'd0; mode=2'd0; end
15'd23555: begin base_addr=20'd718362; period=17'd0; mode=2'd0; end
15'd23556: begin base_addr=20'd719162; period=17'd0; mode=2'd0; end
15'd23557: begin base_addr=20'd719962; period=17'd0; mode=2'd0; end
15'd23558: begin base_addr=20'd720762; period=17'd0; mode=2'd0; end
15'd23559: begin base_addr=20'd721562; period=17'd0; mode=2'd0; end
15'd23560: begin base_addr=20'd722362; period=17'd0; mode=2'd0; end
15'd23561: begin base_addr=20'd723162; period=17'd0; mode=2'd0; end
15'd23562: begin base_addr=20'd723962; period=17'd0; mode=2'd0; end
15'd23563: begin base_addr=20'd724762; period=17'd0; mode=2'd0; end
15'd23564: begin base_addr=20'd725562; period=17'd0; mode=2'd2; end
15'd23565: begin base_addr=20'd725962; period=17'd0; mode=2'd2; end
15'd23566: begin base_addr=20'd726362; period=17'd0; mode=2'd2; end
15'd23567: begin base_addr=20'd726762; period=17'd0; mode=2'd2; end
15'd23568: begin base_addr=20'd727162; period=17'd0; mode=2'd2; end
15'd23569: begin base_addr=20'd727562; period=17'd0; mode=2'd2; end
15'd23570: begin base_addr=20'd727962; period=17'd0; mode=2'd2; end
15'd23571: begin base_addr=20'd728362; period=17'd0; mode=2'd2; end
15'd23572: begin base_addr=20'd728762; period=17'd0; mode=2'd2; end
15'd23573: begin base_addr=20'd729162; period=17'd0; mode=2'd2; end
15'd23574: begin base_addr=20'd729562; period=17'd0; mode=2'd2; end
15'd23575: begin base_addr=20'd729962; period=17'd0; mode=2'd2; end
15'd23576: begin base_addr=20'd730362; period=17'd0; mode=2'd2; end
15'd23577: begin base_addr=20'd730762; period=17'd0; mode=2'd2; end
15'd23578: begin base_addr=20'd731162; period=17'd0; mode=2'd2; end
15'd23579: begin base_addr=20'd731562; period=17'd0; mode=2'd2; end
15'd23580: begin base_addr=20'd731962; period=17'd0; mode=2'd2; end
15'd23581: begin base_addr=20'd732362; period=17'd0; mode=2'd2; end
15'd23582: begin base_addr=20'd732762; period=17'd0; mode=2'd2; end
15'd23583: begin base_addr=20'd733162; period=17'd0; mode=2'd2; end
15'd23584: begin base_addr=20'd733562; period=17'd0; mode=2'd2; end
15'd23585: begin base_addr=20'd733962; period=17'd0; mode=2'd2; end
15'd23586: begin base_addr=20'd734362; period=17'd0; mode=2'd2; end
15'd23587: begin base_addr=20'd734762; period=17'd0; mode=2'd2; end
15'd23588: begin base_addr=20'd735162; period=17'd0; mode=2'd2; end
15'd23589: begin base_addr=20'd735562; period=17'd0; mode=2'd2; end
15'd23590: begin base_addr=20'd735962; period=17'd0; mode=2'd2; end
15'd23591: begin base_addr=20'd736362; period=17'd0; mode=2'd2; end
15'd23592: begin base_addr=20'd736762; period=17'd0; mode=2'd2; end
15'd23593: begin base_addr=20'd737162; period=17'd0; mode=2'd2; end
15'd23594: begin base_addr=20'd737562; period=17'd0; mode=2'd2; end
15'd23595: begin base_addr=20'd737962; period=17'd0; mode=2'd2; end
15'd23596: begin base_addr=20'd738362; period=17'd0; mode=2'd2; end
15'd23597: begin base_addr=20'd738762; period=17'd0; mode=2'd2; end
15'd23598: begin base_addr=20'd739162; period=17'd0; mode=2'd2; end
15'd23599: begin base_addr=20'd739562; period=17'd0; mode=2'd2; end
15'd23600: begin base_addr=20'd739962; period=17'd0; mode=2'd2; end
15'd23601: begin base_addr=20'd740362; period=17'd0; mode=2'd2; end
15'd23602: begin base_addr=20'd740762; period=17'd0; mode=2'd2; end
15'd23603: begin base_addr=20'd741162; period=17'd0; mode=2'd2; end
15'd23604: begin base_addr=20'd741562; period=17'd0; mode=2'd2; end
15'd23605: begin base_addr=20'd741962; period=17'd0; mode=2'd2; end
15'd24577: begin base_addr=20'd742362; period=17'd0; mode=2'd1; end
15'd24578: begin base_addr=20'd742522; period=17'd0; mode=2'd1; end
15'd24579: begin base_addr=20'd742682; period=17'd0; mode=2'd1; end
15'd24580: begin base_addr=20'd742842; period=17'd0; mode=2'd1; end
15'd24581: begin base_addr=20'd743002; period=17'd0; mode=2'd1; end
15'd24582: begin base_addr=20'd743162; period=17'd0; mode=2'd1; end
15'd24583: begin base_addr=20'd743322; period=17'd0; mode=2'd1; end
15'd24584: begin base_addr=20'd743482; period=17'd0; mode=2'd1; end
15'd24585: begin base_addr=20'd743642; period=17'd0; mode=2'd1; end
15'd24586: begin base_addr=20'd743802; period=17'd0; mode=2'd1; end
15'd24587: begin base_addr=20'd743962; period=17'd0; mode=2'd1; end
15'd24588: begin base_addr=20'd744122; period=17'd0; mode=2'd1; end
15'd24589: begin base_addr=20'd744282; period=17'd0; mode=2'd1; end
15'd24590: begin base_addr=20'd744442; period=17'd0; mode=2'd1; end
15'd24591: begin base_addr=20'd744602; period=17'd0; mode=2'd1; end
15'd24592: begin base_addr=20'd744762; period=17'd0; mode=2'd1; end
15'd24593: begin base_addr=20'd744922; period=17'd0; mode=2'd1; end
15'd24594: begin base_addr=20'd745082; period=17'd0; mode=2'd1; end
15'd24595: begin base_addr=20'd745242; period=17'd0; mode=2'd1; end
15'd24596: begin base_addr=20'd745402; period=17'd0; mode=2'd1; end
15'd24597: begin base_addr=20'd745562; period=17'd0; mode=2'd1; end
15'd24598: begin base_addr=20'd745722; period=17'd0; mode=2'd1; end
15'd24599: begin base_addr=20'd745882; period=17'd0; mode=2'd1; end
15'd24600: begin base_addr=20'd746042; period=17'd0; mode=2'd1; end
15'd24601: begin base_addr=20'd746202; period=17'd0; mode=2'd1; end
15'd24602: begin base_addr=20'd746362; period=17'd0; mode=2'd1; end
15'd24603: begin base_addr=20'd746522; period=17'd0; mode=2'd1; end
15'd24604: begin base_addr=20'd746682; period=17'd0; mode=2'd1; end
15'd24605: begin base_addr=20'd746842; period=17'd0; mode=2'd1; end
15'd24606: begin base_addr=20'd747002; period=17'd0; mode=2'd1; end
15'd24607: begin base_addr=20'd747162; period=17'd0; mode=2'd1; end
15'd24608: begin base_addr=20'd747322; period=17'd0; mode=2'd1; end
15'd24609: begin base_addr=20'd747482; period=17'd0; mode=2'd1; end
15'd24610: begin base_addr=20'd747642; period=17'd0; mode=2'd1; end
15'd24611: begin base_addr=20'd747802; period=17'd0; mode=2'd1; end
15'd24612: begin base_addr=20'd747962; period=17'd0; mode=2'd1; end
15'd24613: begin base_addr=20'd748122; period=17'd0; mode=2'd1; end
15'd24614: begin base_addr=20'd748282; period=17'd0; mode=2'd1; end
15'd24615: begin base_addr=20'd748442; period=17'd0; mode=2'd1; end
15'd24616: begin base_addr=20'd748602; period=17'd0; mode=2'd1; end
15'd24617: begin base_addr=20'd748762; period=17'd0; mode=2'd1; end
15'd24618: begin base_addr=20'd748922; period=17'd0; mode=2'd1; end
15'd24619: begin base_addr=20'd749082; period=17'd0; mode=2'd1; end
15'd24620: begin base_addr=20'd749242; period=17'd0; mode=2'd1; end
15'd24621: begin base_addr=20'd749402; period=17'd0; mode=2'd1; end
15'd24622: begin base_addr=20'd749562; period=17'd0; mode=2'd1; end
15'd24623: begin base_addr=20'd749722; period=17'd0; mode=2'd1; end
15'd24624: begin base_addr=20'd749882; period=17'd0; mode=2'd1; end
15'd24625: begin base_addr=20'd750042; period=17'd0; mode=2'd1; end
15'd24626: begin base_addr=20'd750202; period=17'd0; mode=2'd1; end
15'd24627: begin base_addr=20'd750362; period=17'd0; mode=2'd1; end
15'd24628: begin base_addr=20'd750522; period=17'd0; mode=2'd1; end
15'd24629: begin base_addr=20'd750682; period=17'd0; mode=2'd1; end
15'd24630: begin base_addr=20'd750842; period=17'd0; mode=2'd1; end
15'd24631: begin base_addr=20'd751002; period=17'd0; mode=2'd1; end
15'd24632: begin base_addr=20'd751162; period=17'd0; mode=2'd1; end
15'd24633: begin base_addr=20'd751322; period=17'd0; mode=2'd1; end
15'd24634: begin base_addr=20'd751482; period=17'd0; mode=2'd1; end
15'd24635: begin base_addr=20'd751642; period=17'd0; mode=2'd1; end
15'd24636: begin base_addr=20'd751802; period=17'd0; mode=2'd1; end
15'd24637: begin base_addr=20'd751962; period=17'd0; mode=2'd1; end
15'd24638: begin base_addr=20'd752122; period=17'd0; mode=2'd1; end
15'd24639: begin base_addr=20'd752282; period=17'd0; mode=2'd1; end
15'd24640: begin base_addr=20'd752442; period=17'd0; mode=2'd1; end
15'd24641: begin base_addr=20'd752602; period=17'd0; mode=2'd1; end
15'd24642: begin base_addr=20'd752762; period=17'd0; mode=2'd1; end
15'd24643: begin base_addr=20'd752922; period=17'd0; mode=2'd1; end
15'd24644: begin base_addr=20'd753082; period=17'd0; mode=2'd1; end
15'd24645: begin base_addr=20'd753242; period=17'd0; mode=2'd1; end
15'd24646: begin base_addr=20'd753402; period=17'd0; mode=2'd1; end
15'd24647: begin base_addr=20'd753562; period=17'd0; mode=2'd1; end
15'd24648: begin base_addr=20'd753722; period=17'd0; mode=2'd1; end
15'd24649: begin base_addr=20'd753882; period=17'd0; mode=2'd1; end
15'd24650: begin base_addr=20'd754042; period=17'd0; mode=2'd1; end
15'd24651: begin base_addr=20'd754202; period=17'd0; mode=2'd1; end
15'd24652: begin base_addr=20'd754362; period=17'd0; mode=2'd1; end
15'd24653: begin base_addr=20'd754522; period=17'd0; mode=2'd1; end
15'd24654: begin base_addr=20'd754682; period=17'd0; mode=2'd1; end
15'd24655: begin base_addr=20'd754842; period=17'd0; mode=2'd1; end
15'd24656: begin base_addr=20'd755002; period=17'd0; mode=2'd1; end
15'd24657: begin base_addr=20'd755162; period=17'd0; mode=2'd1; end
15'd24658: begin base_addr=20'd755322; period=17'd0; mode=2'd1; end
15'd24659: begin base_addr=20'd755482; period=17'd0; mode=2'd1; end
15'd24660: begin base_addr=20'd755642; period=17'd0; mode=2'd1; end
15'd24661: begin base_addr=20'd755802; period=17'd0; mode=2'd1; end
15'd24662: begin base_addr=20'd755962; period=17'd0; mode=2'd1; end
15'd24663: begin base_addr=20'd756122; period=17'd0; mode=2'd1; end
15'd24664: begin base_addr=20'd756282; period=17'd0; mode=2'd1; end
15'd24665: begin base_addr=20'd756442; period=17'd0; mode=2'd1; end
15'd24666: begin base_addr=20'd756602; period=17'd0; mode=2'd1; end
15'd24667: begin base_addr=20'd756762; period=17'd0; mode=2'd1; end
15'd24668: begin base_addr=20'd756922; period=17'd0; mode=2'd1; end
15'd24669: begin base_addr=20'd757082; period=17'd0; mode=2'd1; end
15'd24670: begin base_addr=20'd757242; period=17'd0; mode=2'd1; end
15'd24671: begin base_addr=20'd757402; period=17'd0; mode=2'd1; end
15'd24672: begin base_addr=20'd757562; period=17'd0; mode=2'd1; end
15'd24673: begin base_addr=20'd757722; period=17'd0; mode=2'd1; end
15'd24674: begin base_addr=20'd757882; period=17'd0; mode=2'd1; end
15'd24675: begin base_addr=20'd758042; period=17'd0; mode=2'd1; end
15'd24676: begin base_addr=20'd758202; period=17'd0; mode=2'd1; end
15'd24677: begin base_addr=20'd758362; period=17'd0; mode=2'd1; end
15'd24678: begin base_addr=20'd758522; period=17'd0; mode=2'd1; end
15'd24679: begin base_addr=20'd758682; period=17'd0; mode=2'd1; end
15'd24680: begin base_addr=20'd758842; period=17'd0; mode=2'd1; end
15'd24681: begin base_addr=20'd759002; period=17'd0; mode=2'd1; end
15'd24682: begin base_addr=20'd759162; period=17'd0; mode=2'd1; end
15'd24683: begin base_addr=20'd759322; period=17'd0; mode=2'd1; end
15'd24684: begin base_addr=20'd759482; period=17'd0; mode=2'd1; end
15'd24685: begin base_addr=20'd759642; period=17'd0; mode=2'd1; end
15'd24686: begin base_addr=20'd759802; period=17'd0; mode=2'd1; end
15'd24687: begin base_addr=20'd759962; period=17'd0; mode=2'd1; end
15'd24688: begin base_addr=20'd760122; period=17'd0; mode=2'd1; end
15'd24689: begin base_addr=20'd760282; period=17'd0; mode=2'd1; end
15'd24690: begin base_addr=20'd760442; period=17'd0; mode=2'd1; end
15'd24691: begin base_addr=20'd760602; period=17'd0; mode=2'd1; end
15'd24692: begin base_addr=20'd760762; period=17'd0; mode=2'd1; end
15'd24693: begin base_addr=20'd760922; period=17'd0; mode=2'd1; end
15'd24694: begin base_addr=20'd761082; period=17'd0; mode=2'd1; end
15'd24695: begin base_addr=20'd761242; period=17'd0; mode=2'd1; end
15'd24696: begin base_addr=20'd761402; period=17'd0; mode=2'd1; end
15'd24697: begin base_addr=20'd761562; period=17'd0; mode=2'd1; end
15'd24698: begin base_addr=20'd761722; period=17'd0; mode=2'd1; end
15'd24699: begin base_addr=20'd761882; period=17'd0; mode=2'd1; end
15'd24700: begin base_addr=20'd762042; period=17'd0; mode=2'd1; end
15'd24701: begin base_addr=20'd762202; period=17'd0; mode=2'd1; end
15'd24702: begin base_addr=20'd762362; period=17'd0; mode=2'd1; end
15'd24703: begin base_addr=20'd762522; period=17'd0; mode=2'd1; end
15'd24704: begin base_addr=20'd762682; period=17'd0; mode=2'd1; end
15'd24705: begin base_addr=20'd762842; period=17'd0; mode=2'd1; end
15'd24706: begin base_addr=20'd763002; period=17'd0; mode=2'd1; end
15'd24707: begin base_addr=20'd763162; period=17'd0; mode=2'd1; end
15'd24708: begin base_addr=20'd763322; period=17'd0; mode=2'd1; end
15'd24709: begin base_addr=20'd763482; period=17'd0; mode=2'd1; end
15'd24710: begin base_addr=20'd763642; period=17'd0; mode=2'd1; end
15'd24711: begin base_addr=20'd763802; period=17'd0; mode=2'd1; end
15'd24712: begin base_addr=20'd763962; period=17'd0; mode=2'd1; end
15'd24713: begin base_addr=20'd764122; period=17'd0; mode=2'd1; end
15'd24714: begin base_addr=20'd764282; period=17'd0; mode=2'd1; end
15'd24715: begin base_addr=20'd764442; period=17'd0; mode=2'd1; end
15'd24716: begin base_addr=20'd764602; period=17'd0; mode=2'd1; end
15'd24717: begin base_addr=20'd764762; period=17'd0; mode=2'd1; end
15'd24718: begin base_addr=20'd764922; period=17'd0; mode=2'd1; end
15'd24719: begin base_addr=20'd765082; period=17'd0; mode=2'd1; end
15'd24720: begin base_addr=20'd765242; period=17'd0; mode=2'd1; end
15'd24721: begin base_addr=20'd765402; period=17'd0; mode=2'd1; end
15'd24722: begin base_addr=20'd765562; period=17'd0; mode=2'd1; end
15'd24723: begin base_addr=20'd765722; period=17'd0; mode=2'd1; end
15'd24724: begin base_addr=20'd765882; period=17'd0; mode=2'd1; end
15'd24725: begin base_addr=20'd766042; period=17'd0; mode=2'd1; end
15'd24726: begin base_addr=20'd766202; period=17'd0; mode=2'd1; end
15'd24727: begin base_addr=20'd766362; period=17'd0; mode=2'd1; end
15'd24728: begin base_addr=20'd766522; period=17'd0; mode=2'd1; end
15'd24729: begin base_addr=20'd766682; period=17'd0; mode=2'd1; end
15'd24730: begin base_addr=20'd766842; period=17'd0; mode=2'd1; end
15'd24731: begin base_addr=20'd767002; period=17'd0; mode=2'd1; end
15'd24732: begin base_addr=20'd767162; period=17'd0; mode=2'd1; end
15'd24733: begin base_addr=20'd767322; period=17'd0; mode=2'd1; end
15'd24734: begin base_addr=20'd767482; period=17'd0; mode=2'd1; end
15'd24735: begin base_addr=20'd767642; period=17'd0; mode=2'd1; end
15'd24736: begin base_addr=20'd767802; period=17'd0; mode=2'd1; end
15'd24737: begin base_addr=20'd767962; period=17'd0; mode=2'd1; end
15'd24738: begin base_addr=20'd768122; period=17'd0; mode=2'd1; end
   default: begin end
  endcase
 end
 // Modulo e produto por bit: evita divisores e multiplicadores largos na rota critica.
 localparam IDLE=3'd0, REDUCE=3'd1, PREP_HAND=3'd2, MULTIPLY=3'd3, FINISH=3'd4;
 reg [2:0] state;
 reg [19:0] base_reg;
 reg [1:0] mode_reg;
 reg [16:0] phase, tick_reg, work, modulus;
 reg [17:0] rem_reg;
 reg [4:0] count;
 reg [31:0] step_reg,initial_reg,product,multiplicand;
 wire [17:0] rem_next={rem_reg[16:0],work[16]};
 wire [17:0] reduced=rem_next>={1'b0,modulus}?rem_next-{1'b0,modulus}:rem_next;
 wire [16:0] beat_tick=(rem_reg==0)?tick_reg:(rem_reg==1)?tick_reg+17'd3:tick_reg-rem_reg[16:0]+17'd10;
 wire [31:0] hand_phase=initial_reg-product;
 always @(posedge clk or negedge rst_n)
 begin
  if(!rst_n)
  begin
   state<=IDLE;valid<=0;fault<=0;addr<=0;quad_mode<=0;base_reg<=0;mode_reg<=0;
   phase<=0;tick_reg<=0;work<=0;modulus<=0;rem_reg<=0;count<=0;step_reg<=0;initial_reg<=0;product<=0;multiplicand<=0;
  end
  else
  begin
   valid<=0;
   case(state)
    IDLE: if(start)
    begin
     base_reg<=base_addr;mode_reg<=mode;tick_reg<=tick;step_reg<=hand_step;initial_reg<=hand_initial;
     fault<=base_addr==0;
     if(mode==3 || period!=0)
     begin work<=tick;modulus<=mode==3?17'd10:period;rem_reg<=0;count<=0;state<=REDUCE;end
     else begin phase<=(mode==1 || mode==2)?tick>>1:tick;state<=FINISH;end
    end
    REDUCE:
    begin
     rem_reg<=reduced;work<=work<<1;
     if(count==16)
     begin phase<=reduced[16:0];state<=mode_reg==3?PREP_HAND:FINISH;end
     else count<=count+1'b1;
    end
    PREP_HAND: begin work<=beat_tick;product<=0;multiplicand<=step_reg;count<=0;state<=MULTIPLY;end
    MULTIPLY:
    begin
     if(work[0]) product<=product+multiplicand;
     work<=work>>1;multiplicand<=multiplicand<<1;
     if(count==16)state<=FINISH;
     else count<=count+1'b1;
    end
    FINISH:
    begin
     addr<=base_reg+((mode_reg==3)?{8'd0,hand_phase[31:22],2'b00}:({3'd0,phase}<<(mode_reg==1?1:2)));
     quad_mode<=mode_reg==1;valid<=1;state<=IDLE;
    end
    default: state<=IDLE;
   endcase
  end
 end
endmodule
