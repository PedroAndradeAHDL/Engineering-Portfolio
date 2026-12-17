`timescale 1ns/1ps
// V560: interpolacao Z/UV afim exata, LANES=4/8/16. Saida registrada em cada aceite.
// Nenhuma divisao nem multiplicacao no caminho repetido de grupos/pixels.
// Seis divisoes por triangulo e produtos iniciais sao feitos no setup.
// Transicoes do estado DDA SOMENTE em group_accepted, junto da geometria.
module Incremental_Interpolator_Pipeline #(parameter integer LANES=8, parameter integer ALIGN_BITS=$clog2(LANES), parameter integer EARLY_ATTR=0, parameter integer OPT_TRAVERSAL=0, parameter integer PARALLEL_INIT=1, parameter integer VARIABLE_LATENCY=1)
    (
        input clk,
        input rst,
        input init_start,
        input init_valid,
        input signed [66:0] area_q32,
        input signed [66:0] f_start_bc,f_start_ca,
        input signed [66:0] step_x_bc,step_x_ca,
        input signed [66:0] step_y_bc,step_y_ca,
        input [ALIGN_BITS-1:0] align_pixels,
        input [15:0] z0,z1,z2,
        input signed [31:0] u0,u1,u2,v0,v1,v2,
        input interp_start,
        input [LANES-1:0] lane_enable,
        input group_accepted,
        input next_row,
        input jump_four, input init_wide,
        input last_row,
        output reg ready,
        output [16*LANES-1:0] pixel_z_lanes,
        output [32*LANES-1:0] pixel_u_lanes,
        output [32*LANES-1:0] pixel_v_lanes,
        output [17*LANES-1:0] alpha_lanes,
        output [17*LANES-1:0] beta_lanes,
        output [17*LANES-1:0] gamma_lanes,
        output reg [LANES-1:0] interp_valid,
        output reg done,
        input prep_start, input prep_valid,
        input signed [66:0] prep_area,prep_f_bc,prep_f_ca,prep_dx_bc,prep_dx_ca,prep_dy_bc,prep_dy_ca,
        input [ALIGN_BITS-1:0] prep_align,
        output prep_done,output prep_error
    );
        localparam [2:0] ST_WAIT_SETUP=3'd0,
                         ST_LOAD=3'd1,
                         ST_STEP2=3'd2,
                         ST_STEP3=3'd3,
                         ST_STEP4=3'd4,
                         ST_RUN=3'd5, ST_JUMP4=3'd6, ST_JUMP_LIMIT=3'd7;
        reg [2:0] state;
        reg allow_pixels,wide_triangle;
        wire setup_ready,setup_error;
        wire [66:0] den_setup;
        wire signed [83:0] sq0a,sq0b,sqxa,sqxb,sqya,sqyb;
        wire [66:0] sr0a,sr0b,srxa,srxb,srya,sryb;
        Triangle_Attribute_Setup #(.ALIGN_BITS(ALIGN_BITS),.VARIABLE_LATENCY(VARIABLE_LATENCY)) u_setup
            (
                .clk(clk),.rst(rst),.start(EARLY_ATTR ? prep_start : init_start),.valid_triangle(EARLY_ATTR ? prep_valid : init_valid),
                .area_q32(EARLY_ATTR ? prep_area : area_q32),
                .f_start_bc(EARLY_ATTR ? prep_f_bc : f_start_bc),.f_start_ca(EARLY_ATTR ? prep_f_ca : f_start_ca),
                .step_x_bc(EARLY_ATTR ? prep_dx_bc : step_x_bc),.step_x_ca(EARLY_ATTR ? prep_dx_ca : step_x_ca),
                .step_y_bc(EARLY_ATTR ? prep_dy_bc : step_y_bc),.step_y_ca(EARLY_ATTR ? prep_dy_ca : step_y_ca),
                .align_pixels(EARLY_ATTR ? prep_align : align_pixels),
                .ready(setup_ready),.error(setup_error),.den(den_setup),
                .q0a(sq0a),.q0b(sq0b),.qxa(sqxa),.qxb(sqxb),
                .qya(sqya),.qyb(sqyb),
                .r0a(sr0a),.r0b(sr0b),.rxa(srxa),.rxb(srxb),
                .rya(srya),.ryb(sryb)
            );
        assign prep_done=setup_ready || setup_error;
        assign prep_error=setup_error;
        reg [66:0] den;
        reg signed [16:0] dz0,dz1;
        reg signed [32:0] du0,du1,dv0,dv1;
        reg [15:0] z2_reg;
        reg signed [31:0] u2_reg,v2_reg;

        // Group- and row-base independent quotient/remainder states.
        reg signed [83:0] gqa,gqb,rqa,rqb;
        reg [66:0] gra,grb,rra,rrb;
        reg signed [63:0] gsz,gsu,gsv,rsz,rsu,rsv;

        // Normalized displacement vectors for +1..+LANES columns and +1 row.
        reg signed [83:0] xqa[1:LANES],xqb[1:LANES],yqa,yqb;
        reg [66:0] xra[1:LANES],xrb[1:LANES],yra,yrb;
        reg signed [63:0] xsz[1:LANES],xsu[1:LANES],xsv[1:LANES];
        reg signed [63:0] ysz,ysu,ysv;
        // V570: limites registrados para carry de cada deslocamento.
        reg [66:0] xlimit_a[1:LANES],xlimit_b[1:LANES],ylimit_a,ylimit_b;
        reg signed [63:0] dz_both,du_both,dv_both;

        function signed [63:0] corrected_value;
            input signed [63:0] base,delta,d0,d1,dboth;
            input ca,cb;
            reg signed [63:0] correction;
            reg [63:0] sum_bits,carry_bits;
            begin
                case ({ca,cb})
                    2'b00: correction=64'sd0;
                    2'b01: correction=d1;
                    2'b10: correction=d0;
                    2'b11: correction=dboth;
                    default: correction=64'sbx;
                endcase
                sum_bits=base ^ delta ^ correction;
                carry_bits=(base & delta) | (base & correction) | (delta & correction);
                corrected_value=sum_bits+(carry_bits<<1);
            end
        endfunction

        // Para restos euclidianos, rleft+rright>=den equivale a
        // rleft>=den-rright. Dois candidatos do resto em paralelo.
        function [150:0] qadd_fast;
            input signed [83:0] qleft,qright;
            input [66:0] rleft,rright,limit;
            reg carry;
            reg signed [83:0] qnext;
            reg [66:0] rnext;
            begin
                carry=(rleft>=limit);
                qnext=(qleft+qright)+{{83{1'b0}},carry};
                rnext=carry ? (rleft-limit) : (rleft+rright);
                qadd_fast={qnext,rnext};
            end
        endfunction

        // Addition in the Euclidean quotient/remainder representation.
        function [150:0] qadd;
            input signed [83:0] qleft,qright;
            input [66:0] rleft,rright,divisor;
            reg [67:0] total;
            reg carry;
            reg signed [83:0] qnext;
            reg [66:0] rnext;
            begin
                total = {1'b0,rleft}+{1'b0,rright};
                carry = (total >= {1'b0,divisor});
                qnext = qleft+qright+{{83{1'b0}},carry};
                rnext = carry ? (total-{1'b0,divisor}) : total;
                qadd = {qnext,rnext};
            end
        endfunction

        // V513: expansao 1->2->4->8->16 em quatro fases de dois ciclos.
        // Primeiro registra o limite do resto; depois soma deslocamentos.
        // Caminhos de rasterizacao e saltos V5121 permanecem intactos.
        localparam integer USE_PARALLEL_INIT=(PARALLEL_INIT!=0 && LANES==16);
        function integer build_base;
            input integer index;
            begin
                if(index<=2) build_base=1;
                else if(index<=4) build_base=2;
                else if(index<=8) build_base=4;
                else build_base=8;
            end
        endfunction
        reg build_expand;
        reg [66:0] build_limit_a,build_limit_b;
        wire [150:0] parallel_a[2:LANES],parallel_b[2:LANES];
        wire signed [63:0] parallel_z[2:LANES],parallel_u[2:LANES],parallel_v[2:LANES];
        genvar b;
        generate
            if(USE_PARALLEL_INIT)
            begin : Gen_Parallel_Build
                for(b=2;b<=LANES;b=b+1)
                begin : Gen_Offset
                    localparam integer BASE=build_base(b);
                    localparam integer LEFT=b-BASE;
                    wire carry_a=(xra[LEFT]>=build_limit_a);
                    wire carry_b=(xrb[LEFT]>=build_limit_b);
                    assign parallel_a[b]=qadd_fast(xqa[LEFT],xqa[BASE],xra[LEFT],xra[BASE],build_limit_a);
                    assign parallel_b[b]=qadd_fast(xqb[LEFT],xqb[BASE],xrb[LEFT],xrb[BASE],build_limit_b);
                    assign parallel_z[b]=corrected_value(xsz[LEFT],xsz[BASE],dz0,dz1,dz_both,carry_a,carry_b);
                    assign parallel_u[b]=corrected_value(xsu[LEFT],xsu[BASE],du0,du1,du_both,carry_a,carry_b);
                    assign parallel_v[b]=corrected_value(xsv[LEFT],xsv[BASE],dv0,dv1,dv_both,carry_a,carry_b);
                end
            end
        endgenerate
        reg [ALIGN_BITS:0] build_index;
        reg signed [83:0] build_qa,build_qb;
        reg [66:0] build_ra,build_rb;
        reg signed [63:0] build_z,build_u,build_v;
        wire [150:0] add_a=qadd(build_qa,xqa[1],build_ra,xra[1],den);
        wire [150:0] add_b=qadd(build_qb,xqb[1],build_rb,xrb[1],den);
        wire ca=({1'b0,build_ra}+{1'b0,xra[1]} >= {1'b0,den});
        wire cb=({1'b0,build_rb}+{1'b0,xrb[1]} >= {1'b0,den});
        wire signed [63:0] build_next_z=corrected_value(build_z,xsz[1],dz0,dz1,dz_both,ca,cb);
        wire signed [63:0] build_next_u=corrected_value(build_u,xsu[1],du0,du1,du_both,ca,cb);
        wire signed [63:0] build_next_v=corrected_value(build_v,xsv[1],dv0,dv1,dv_both,ca,cb);

        // Truncating all products to low 64 bits is exact for required
        // output slices: Z[31:16], U/V[47:16].
        wire signed [63:0] sz0 = ($signed({48'd0,z2_reg}) <<< 16) +
                                   ($signed(sq0a[63:0])*$signed(dz0)) +
                                   ($signed(sq0b[63:0])*$signed(dz1));
        wire signed [63:0] su0 = ($signed({{32{u2_reg[31]}},u2_reg}) <<< 16) +
                                   ($signed(sq0a[63:0])*$signed(du0)) +
                                   ($signed(sq0b[63:0])*$signed(du1));
        wire signed [63:0] sv0 = ($signed({{32{v2_reg[31]}},v2_reg}) <<< 16) +
                                   ($signed(sq0a[63:0])*$signed(dv0)) +
                                   ($signed(sq0b[63:0])*$signed(dv1));
        wire signed [63:0] xsz1 = ($signed(sqxa[63:0])*$signed(dz0)) +
                                    ($signed(sqxb[63:0])*$signed(dz1));
        wire signed [63:0] xsu1 = ($signed(sqxa[63:0])*$signed(du0)) +
                                    ($signed(sqxb[63:0])*$signed(du1));
        wire signed [63:0] xsv1 = ($signed(sqxa[63:0])*$signed(dv0)) +
                                    ($signed(sqxb[63:0])*$signed(dv1));
        wire signed [63:0] ysz1 = ($signed(sqya[63:0])*$signed(dz0)) +
                                    ($signed(sqyb[63:0])*$signed(dz1));
        wire signed [63:0] ysu1 = ($signed(sqya[63:0])*$signed(du0)) +
                                    ($signed(sqyb[63:0])*$signed(du1));
        wire signed [63:0] ysv1 = ($signed(sqya[63:0])*$signed(dv0)) +
                                    ($signed(sqyb[63:0])*$signed(dv1));

        // Build the four-group displacement by two exact doublings of the
        // normalized LANES displacement. No division or general multiplier.
        reg signed [83:0] jump_qa,jump_qb;
        reg [66:0] jump_ra,jump_rb,jump_la,jump_lb;
        reg signed [63:0] jump_z,jump_u,jump_v;
        wire [150:0] double_a=qadd(jump_qa,jump_qa,jump_ra,jump_ra,den);
        wire [150:0] double_b=qadd(jump_qb,jump_qb,jump_rb,jump_rb,den);
        wire double_ca=({1'b0,jump_ra}+{1'b0,jump_ra}>={1'b0,den});
        wire double_cb=({1'b0,jump_rb}+{1'b0,jump_rb}>={1'b0,den});
        wire use_jump=OPT_TRAVERSAL && jump_four;
        // V5.12.1: speculative, exact next states. The edge decision
        // selects completed quotient/remainder and attribute results;
        // it is not an operand of any carry comparator or DDA adder.
        wire [150:0] normal_a=qadd_fast(gqa,xqa[LANES],gra,xra[LANES],xlimit_a[LANES]);
        wire [150:0] normal_b=qadd_fast(gqb,xqb[LANES],grb,xrb[LANES],xlimit_b[LANES]);
        wire [150:0] skip_a=qadd_fast(gqa,jump_qa,gra,jump_ra,jump_la);
        wire [150:0] skip_b=qadd_fast(gqb,jump_qb,grb,jump_rb,jump_lb);
        wire carry_normal_a=(gra>=xlimit_a[LANES]);
        wire carry_normal_b=(grb>=xlimit_b[LANES]);
        wire carry_skip_a=(gra>=jump_la);
        wire carry_skip_b=(grb>=jump_lb);
        wire [150:0] adv_xa=use_jump ? skip_a : normal_a;
        wire [150:0] adv_xb=use_jump ? skip_b : normal_b;
        wire [150:0] adv_ya=qadd_fast(rqa,yqa,rra,yra,ylimit_a);
        wire [150:0] adv_yb=qadd_fast(rqb,yqb,rrb,yrb,ylimit_b);
        wire carry_ya=(rra>=ylimit_a);
        wire carry_yb=(rrb>=ylimit_b);
        (* keep *) wire signed [63:0] normal_z=corrected_value(gsz,xsz[LANES],dz0,dz1,dz_both,carry_normal_a,carry_normal_b);
        (* keep *) wire signed [63:0] skip_z=corrected_value(gsz,jump_z,dz0,dz1,dz_both,carry_skip_a,carry_skip_b);
        wire signed [63:0] adv_xsz=use_jump ? skip_z : normal_z;
        (* keep *) wire signed [63:0] normal_u=corrected_value(gsu,xsu[LANES],du0,du1,du_both,carry_normal_a,carry_normal_b);
        (* keep *) wire signed [63:0] skip_u=corrected_value(gsu,jump_u,du0,du1,du_both,carry_skip_a,carry_skip_b);
        wire signed [63:0] adv_xsu=use_jump ? skip_u : normal_u;
        (* keep *) wire signed [63:0] normal_v=corrected_value(gsv,xsv[LANES],dv0,dv1,dv_both,carry_normal_a,carry_normal_b);
        (* keep *) wire signed [63:0] skip_v=corrected_value(gsv,jump_v,dv0,dv1,dv_both,carry_skip_a,carry_skip_b);
        wire signed [63:0] adv_xsv=use_jump ? skip_v : normal_v;
        wire signed [63:0] adv_ysz=corrected_value(rsz,ysz,dz0,dz1,dz_both,carry_ya,carry_yb);
        wire signed [63:0] adv_ysu=corrected_value(rsu,ysu,du0,du1,du_both,carry_ya,carry_yb);
        wire signed [63:0] adv_ysv=corrected_value(rsv,ysv,dv0,dv1,dv_both,carry_ya,carry_yb);

        // Output values for lanes 0,1,2,3 without any per-pixel product/divide.
        reg [15:0] out_z[0:LANES-1];
        reg signed [31:0] out_u[0:LANES-1],out_v[0:LANES-1];
        reg [16:0] out_a[0:LANES-1],out_b[0:LANES-1],out_c[0:LANES-1];
        genvar k;
        generate
            for(k=0;k<LANES;k=k+1)
            begin : Gen_Lane
                wire [150:0] wa,wb;
                wire carry_a,carry_b;
                wire signed [63:0] value_z,value_u,value_v;
                wire [16:0] weight_a,weight_b;
                if(k==0)
                begin : Gen_First
                    assign wa={gqa,gra};
                    assign wb={gqb,grb};
                    assign carry_a=1'b0;
                    assign carry_b=1'b0;
                    assign value_z=gsz;
                    assign value_u=gsu;
                    assign value_v=gsv;
                end
                else
                begin : Gen_Other
                    assign wa=qadd_fast(gqa,xqa[k],gra,xra[k],xlimit_a[k]);
                    assign wb=qadd_fast(gqb,xqb[k],grb,xrb[k],xlimit_b[k]);
                    assign carry_a=(gra>=xlimit_a[k]);
                    assign carry_b=(grb>=xlimit_b[k]);
                    assign value_z=corrected_value(gsz,xsz[k],dz0,dz1,dz_both,carry_a,carry_b);
                    assign value_u=corrected_value(gsu,xsu[k],du0,du1,du_both,carry_a,carry_b);
                    assign value_v=corrected_value(gsv,xsv[k],dv0,dv1,dv_both,carry_a,carry_b);
                end
                assign weight_a=wa[67 +: 17]; // low 17 bits of signed quotient
                assign weight_b=wb[67 +: 17];
                assign pixel_z_lanes[16*k +: 16]=out_z[k];
                assign pixel_u_lanes[32*k +: 32]=out_u[k];
                assign pixel_v_lanes[32*k +: 32]=out_v[k];
                assign alpha_lanes[17*k +: 17]=out_a[k];
                assign beta_lanes[17*k +: 17]=out_b[k];
                assign gamma_lanes[17*k +: 17]=out_c[k];
                always @(posedge clk or negedge rst)
                begin
                    if(!rst)
                    begin
                        out_z[k]<=16'd0;
                        out_u[k]<=32'sd0;
                        out_v[k]<=32'sd0;
                        out_a[k]<=17'd0;
                        out_b[k]<=17'd0;
                        out_c[k]<=17'd0;
                    end
                    else if(interp_start && ready)
                    begin
                        out_z[k]<=(allow_pixels && lane_enable[k]) ? value_z[31:16] : 16'd0;
                        out_u[k]<=(allow_pixels && lane_enable[k]) ? value_u[47:16] : 32'sd0;
                        out_v[k]<=(allow_pixels && lane_enable[k]) ? value_v[47:16] : 32'sd0;
                        out_a[k]<=(allow_pixels && lane_enable[k]) ? weight_a : 17'd0;
                        out_b[k]<=(allow_pixels && lane_enable[k]) ? weight_b : 17'd0;
                        out_c[k]<=(allow_pixels && lane_enable[k]) ? (17'h10000-weight_a-weight_b) : 17'd0;
                    end
                end
            end
        endgenerate

        integer j;
        always @(posedge clk or negedge rst)
        begin
            if(!rst)
            begin
                state<=ST_WAIT_SETUP;
                ready<=1'b0;
                allow_pixels<=1'b0;wide_triangle<=0;
                jump_qa<=0;jump_qb<=0;jump_ra<=0;jump_rb<=0;jump_la<=0;jump_lb<=0;
                jump_z<=0;jump_u<=0;jump_v<=0;
                done<=1'b0;
                interp_valid<={LANES{1'b0}};
                build_expand<=0;build_limit_a<=0;build_limit_b<=0;
                build_index<=0;build_qa<=0;build_qb<=0;build_ra<=0;build_rb<=0;
                build_z<=0;build_u<=0;build_v<=0;
                den<=67'd1;
                dz_both<=0;du_both<=0;dv_both<=0;ylimit_a<=0;ylimit_b<=0;
                dz0<=0;dz1<=0;du0<=0;du1<=0;dv0<=0;dv1<=0;
                z2_reg<=0;u2_reg<=0;v2_reg<=0;
                gqa<=0;gqb<=0;gra<=0;grb<=0;
                rqa<=0;rqb<=0;rra<=0;rrb<=0;
                gsz<=0;gsu<=0;gsv<=0;rsz<=0;rsu<=0;rsv<=0;
                yqa<=0;yqb<=0;yra<=0;yrb<=0;
                ysz<=0;ysu<=0;ysv<=0;
                for(j=1;j<=LANES;j=j+1)
                begin
                    xqa[j]<=0;xqb[j]<=0;xra[j]<=0;xrb[j]<=0;
                    xlimit_a[j]<=0;xlimit_b[j]<=0;
                    xsz[j]<=0;xsu[j]<=0;xsv[j]<=0;
                end
            end
            else
            begin
                done<=1'b0;
                if(init_start)
                begin
                    wide_triangle<=OPT_TRAVERSAL && init_wide;
                    allow_pixels<=init_valid && (area_q32 < 67'sd0);
                    ready<=!(init_valid && (area_q32 < 67'sd0));
                    // In early mode the result is owned by the AS slot until this edge.
                    // ST_LOAD consumes it on the next edge; the next prep may START
                    // on that same edge (nonblocking registers preserve old outputs).
                    state<=(init_valid && (area_q32 < 67'sd0)) ? (EARLY_ATTR ? ST_LOAD : ST_WAIT_SETUP) : ST_RUN;
                    dz0<=$signed({1'b0,z0})-$signed({1'b0,z2});
                    dz1<=$signed({1'b0,z1})-$signed({1'b0,z2});
                    du0<=$signed({u0[31],u0})-$signed({u2[31],u2});
                    du1<=$signed({u1[31],u1})-$signed({u2[31],u2});
                    dv0<=$signed({v0[31],v0})-$signed({v2[31],v2});
                    dv1<=$signed({v1[31],v1})-$signed({v2[31],v2});
                    z2_reg<=z2;u2_reg<=u2;v2_reg<=v2;
                    interp_valid<={LANES{1'b0}};
                end
                else
                begin
                    case(state)
                        ST_WAIT_SETUP:
                        begin
                            if(setup_ready && !setup_error)
                                state<=ST_LOAD;
                        end
                        ST_LOAD:
                        begin
                            den<=den_setup;
                            dz_both<=$signed(dz0)+$signed(dz1);
                            du_both<=$signed(du0)+$signed(du1);
                            dv_both<=$signed(dv0)+$signed(dv1);
                            gqa<=sq0a;gqb<=sq0b;gra<=sr0a;grb<=sr0b;
                            rqa<=sq0a;rqb<=sq0b;rra<=sr0a;rrb<=sr0b;
                            gsz<=sz0;gsu<=su0;gsv<=sv0;
                            rsz<=sz0;rsu<=su0;rsv<=sv0;
                            xqa[1]<=sqxa;xqb[1]<=sqxb;
                            xra[1]<=srxa;xrb[1]<=srxb;
                            xsz[1]<=xsz1;xsu[1]<=xsu1;xsv[1]<=xsv1;
                            yqa<=sqya;yqb<=sqyb;yra<=srya;yrb<=sryb;
                            ysz<=ysz1;ysu<=ysu1;ysv<=ysv1;
                            build_index<=USE_PARALLEL_INIT ? 1 : 2;
                            build_expand<=1'b0;
                            build_qa<=sqxa;build_qb<=sqxb;build_ra<=srxa;build_rb<=srxb;
                            build_z<=xsz1;build_u<=xsu1;build_v<=xsv1;
                            state<=ST_STEP2;
                        end
                        ST_STEP2:
                        begin
                            if(USE_PARALLEL_INIT)
                            begin
                                if(!build_expand)
                                begin
                                    build_limit_a<=den-xra[build_index];
                                    build_limit_b<=den-xrb[build_index];
                                    build_expand<=1'b1;
                                end
                                else
                                begin
                                    for(j=2;j<=LANES;j=j+1)
                                    begin
                                        if(build_index==build_base(j))
                                        begin
                                            xqa[j]<=parallel_a[j][150:67];xra[j]<=parallel_a[j][66:0];
                                            xqb[j]<=parallel_b[j][150:67];xrb[j]<=parallel_b[j][66:0];
                                            xsz[j]<=parallel_z[j];xsu[j]<=parallel_u[j];xsv[j]<=parallel_v[j];
                                        end
                                    end
                                    build_expand<=1'b0;
                                    if(build_index==LANES/2) state<=ST_STEP3;
                                    else build_index<=build_index<<1;
                                end
                            end
                            else
                            begin
                                xqa[build_index]<=add_a[150:67];xra[build_index]<=add_a[66:0];
                                xqb[build_index]<=add_b[150:67];xrb[build_index]<=add_b[66:0];
                                xsz[build_index]<=build_next_z;xsu[build_index]<=build_next_u;xsv[build_index]<=build_next_v;
                                build_qa<=add_a[150:67];build_ra<=add_a[66:0];
                                build_qb<=add_b[150:67];build_rb<=add_b[66:0];
                                build_z<=build_next_z;build_u<=build_next_u;build_v<=build_next_v;
                                if(build_index==LANES)
                                begin
                                    state<=ST_STEP3;
                                end
                                else build_index<=build_index+1'b1;
                            end
                        end
                        ST_STEP3:
                        begin
                            for(j=1;j<=LANES;j=j+1)
                            begin
                                xlimit_a[j]<=den-xra[j];
                                xlimit_b[j]<=den-xrb[j];
                            end
                            ylimit_a<=den-yra;ylimit_b<=den-yrb;
                            if(wide_triangle)
                            begin
                                jump_qa<=xqa[LANES];jump_qb<=xqb[LANES];
                                jump_ra<=xra[LANES];jump_rb<=xrb[LANES];
                                jump_z<=xsz[LANES];jump_u<=xsu[LANES];jump_v<=xsv[LANES];
                                state<=ST_STEP4;
                            end
                            else begin state<=ST_RUN;ready<=1'b1;end
                        end
                        ST_STEP4,ST_JUMP4:
                        begin
                            jump_qa<=double_a[150:67];jump_ra<=double_a[66:0];
                            jump_qb<=double_b[150:67];jump_rb<=double_b[66:0];
                            jump_z<=corrected_value(jump_z,jump_z,dz0,dz1,dz_both,double_ca,double_cb);
                            jump_u<=corrected_value(jump_u,jump_u,du0,du1,du_both,double_ca,double_cb);
                            jump_v<=corrected_value(jump_v,jump_v,dv0,dv1,dv_both,double_ca,double_cb);
                            state<=(state==ST_STEP4)?ST_JUMP4:ST_JUMP_LIMIT;
                        end
                        ST_JUMP_LIMIT:
                        begin
                            jump_la<=den-jump_ra;jump_lb<=den-jump_rb;
                            state<=ST_RUN;ready<=1'b1;
                        end
                        ST_RUN:
                        begin
                            if(interp_start && ready)
                            begin
                                interp_valid<=allow_pixels ? lane_enable : {LANES{1'b0}};
                                done<=1'b1;
                            end
                            if(group_accepted)
                            begin
                                if(next_row && !last_row)
                                begin
                                    rqa<=adv_ya[150:67];rra<=adv_ya[66:0];
                                    rqb<=adv_yb[150:67];rrb<=adv_yb[66:0];
                                    rsz<=adv_ysz;rsu<=adv_ysu;rsv<=adv_ysv;
                                    gqa<=adv_ya[150:67];gra<=adv_ya[66:0];
                                    gqb<=adv_yb[150:67];grb<=adv_yb[66:0];
                                    gsz<=adv_ysz;gsu<=adv_ysu;gsv<=adv_ysv;
                                end
                                else if(!next_row)
                                begin
                                    gqa<=adv_xa[150:67];gra<=adv_xa[66:0];
                                    gqb<=adv_xb[150:67];grb<=adv_xb[66:0];
                                    gsz<=adv_xsz;gsu<=adv_xsu;gsv<=adv_xsv;
                                end
                            end
                        end
                        default:state<=ST_WAIT_SETUP;
                    endcase
                end
            end
        end
endmodule
