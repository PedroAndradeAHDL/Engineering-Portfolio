`timescale 1ns/1ps
// V560: groups aligned to LANES, coverage + exact affine DDA + synchronous Z.
// One triangle at a time. The walker never visits a group twice, and the
// next triangle is not accepted until all depth writes have completed.
// A shared elastic enable freezes both data and metadata on backpressure.
module Raster_Pipeline #(
    parameter integer LANES=8,
    parameter integer ALIGN_BITS=$clog2(LANES),
    parameter integer GROUPS_PER_ROW=800/LANES,
    parameter integer EARLY_ATTR=0,
    parameter integer OPT_TRAVERSAL=0,
    parameter integer PIPE_Z_READ=0
)(
    input clk, input rst, input start, input tri_valid,
    input signed [66:0] area_q32,
    input [15:0] z0,z1,z2,
    input signed [31:0] u0,u1,u2,v0,v1,v2,
    input signed [66:0] F_start_AB,F_start_BC,F_start_CA,
    input signed [66:0] step_x_AB,step_y_AB,step_x_BC,step_y_BC,step_x_CA,step_y_CA,
    input signed [31:0] bbox_min_x,bbox_max_x,bbox_min_y,bbox_max_y,start_corner_x,start_corner_y,
    input is_top_left_AB,is_top_left_BC,is_top_left_CA,
    output reg [9:0] pixel_x,pixel_y,
    output reg [LANES-1:0] pixel_mask,
    output reg [32*LANES-1:0] pixel_u,pixel_v,
    output group_valid,input group_ready,
    output reg busy,output reg done,
    output profile_attr_wait,output profile_group_launch,output [LANES-1:0] profile_coverage,
    input z_ready,output z_rd_en,input z_rd_ready,output [16:0] z_rd_addr,
    input z_rd_rsp_valid,input [16*LANES-1:0] z_rd_data,input z_rd_error,
    output z_wr_en,input z_wr_ready,output reg [16:0] z_wr_addr,
    output reg [16*LANES-1:0] z_wr_data,output [LANES-1:0] z_wr_mask,
    input z_wr_rsp_valid,input z_wr_error,output reg z_fault,
    input prep_start,input prep_valid,
    input signed [66:0] prep_area,prep_f_bc,prep_f_ca,prep_dx_bc,prep_dx_ca,prep_dy_bc,prep_dy_ca,
    input [ALIGN_BITS-1:0] prep_align,
    output prep_done,output prep_error
);
    wire signed [31:0] xmin=bbox_min_x>>>16, xmax=bbox_max_x>>>16;
    wire signed [31:0] ymin=bbox_min_y>>>16, ymax=bbox_max_y>>>16;
    wire usable=tri_valid && area_q32<0 && xmin>=0 && ymin>=0 && xmax<800 && ymax<600 &&
                xmin<=xmax && ymin<=ymax && start_corner_x==bbox_min_x && start_corner_y==bbox_min_y;
    wire accept_start=start && !busy && z_ready;
    reg walking;
    reg [9:0] x,y,x_first,x_min,x_max,y_max;
    reg [16:0] row_addr,group_addr;
    reg signed [66:0] row_ab,row_bc,row_ca,edge_ab,edge_bc,edge_ca;
    reg signed [66:0] dx_ab,dx_bc,dx_ca,dy_ab,dy_bc,dy_ca;
    reg tl_ab,tl_bc,tl_ca;
    function signed [66:0] align_offset;
        input signed [66:0] dx;
        input [ALIGN_BITS-1:0] count;
        reg [3:0] c;
        reg signed [66:0] p0,p1,p2,p3;
        integer i;
        begin
            if(ALIGN_BITS<=4)
            begin
                c=count;
                p0=c[0] ? dx : 67'sd0;
                p1=c[1] ? (dx<<<1) : 67'sd0;
                p2=c[2] ? (dx<<<2) : 67'sd0;
                p3=c[3] ? (dx<<<3) : 67'sd0;
                align_offset=(p0+p1)+(p2+p3);
            end
            else
            begin
                align_offset=0;
                for(i=0;i<ALIGN_BITS;i=i+1)
                    if(count[i]) align_offset=align_offset+(dx<<<i);
            end
        end
    endfunction
    wire [9:0] aligned_x={xmin[9:ALIGN_BITS],{ALIGN_BITS{1'b0}}};
    wire [16:0] first_addr=ymin[9:0]*GROUPS_PER_ROW+(aligned_x>>ALIGN_BITS);
    wire [LANES-1:0] coverage;
    wire bbox_next_row=({1'b0,x}+LANES > {1'b0,x_max});
    // E<0 is inside, with E==0 accepted only for top-left edges.
    // A linear edge excludes an entire segment if both endpoints fail it.
    function outside_edge;
        input signed [66:0] e;
        input tl;
        begin outside_edge=(e>0 || (e==0 && !tl)); end
    endfunction
    reg entered_triangle;
    reg row_end_pending,init_pending;
    reg signed [66:0] align_ab_q,align_bc_q,align_ca_q,start_ab_q,start_bc_q,start_ca_q;
    // Exact sign of the 67-bit modular difference base - neg_offset.
    // A 66-bit unsigned comparison replaces the carry propagation plus sign/zero test.
    function inside_shifted;
        input [66:0] base,neg_offset;
        input tl;
        reg borrow,negative;
        begin
            borrow=(base[65:0]<neg_offset[65:0]);
            negative=base[66]^neg_offset[66]^borrow;
            inside_shifted=negative || (tl && base==neg_offset);
        end
    endfunction
    reg signed [66:0] span_ab,span_bc,span_ca;
    wire empty_group=!(|coverage);
    wire suffix_outside=(outside_edge(edge_ab,tl_ab) && dx_ab>=0) ||
                        (outside_edge(edge_bc,tl_bc) && dx_bc>=0) ||
                        (outside_edge(edge_ca,tl_ca) && dx_ca>=0);
    // The coverage-derived termination is deferred by one cycle ONLY for
    // the rare empty group after entering a triangle, when suffix cannot prove it.
    // DDA takes one unused normal step, then reloads the row base. No pixel is issued.
    wire defer_row=OPT_TRAVERSAL && entered_triangle && empty_group && !suffix_outside && !bbox_next_row && !row_end_pending;
    wire end_empty=OPT_TRAVERSAL && (suffix_outside || row_end_pending);
    wire next_row=bbox_next_row || end_empty;
    // Fixed four-group skip. Only within the current row, never across it.
    wire jump_four=OPT_TRAVERSAL && !bbox_next_row && !suffix_outside && !entered_triangle && !row_end_pending &&
        ({1'b0,x}+4*LANES <= {1'b0,x_max}) &&
        ((outside_edge(edge_ab,tl_ab) && !inside_shifted(edge_ab,span_ab,tl_ab)) ||
         (outside_edge(edge_bc,tl_bc) && !inside_shifted(edge_bc,span_bc,tl_bc)) ||
         (outside_edge(edge_ca,tl_ca) && !inside_shifted(edge_ca,span_ca,tl_ca)));
    wire last_row=(y==y_max);
    // coverage declared before the span logic below
    genvar i;
    generate for(i=0;i<LANES;i=i+1)
    begin : Gen_Coverage
        // Precompute constant lane offsets at triangle start; the hot loop
        // only adds one offset to each registered base edge.
        reg signed [66:0] offset_ab,offset_bc,offset_ca;
        always @(posedge clk or negedge rst)
        begin
            if(!rst)
            begin offset_ab<=0;offset_bc<=0;offset_ca<=0;end
            else if(accept_start)
            begin offset_ab<=-(step_x_AB*i);offset_bc<=-(step_x_BC*i);offset_ca<=-(step_x_CA*i);end
        end
        wire [10:0] lx={1'b0,x}+i;
        assign coverage[i]=(lx>=x_min && lx<=x_max &&
           inside_shifted(edge_ab,offset_ab,tl_ab) && inside_shifted(edge_bc,offset_bc,tl_bc) && inside_shifted(edge_ca,offset_ca,tl_ca));
    end endgenerate
    wire dda_ready;
    wire [16*LANES-1:0] dda_z;
    wire [32*LANES-1:0] dda_u,dda_v;
    wire [LANES-1:0] dda_mask;
    reg s1_valid,s2_valid;
    reg s0_valid;
    reg [9:0] s0_x,s0_y;
    reg [16:0] s0_addr;
    reg [16*LANES-1:0] s1_z;
    reg [32*LANES-1:0] s1_u,s1_v;
    reg [LANES-1:0] s1_mask;
    reg [9:0] s1_x,s1_y;
    reg [16:0] s1_addr;
    // A read and a write can share a clock ONLY for distinct group addresses.
    // z_wr_ready is always true for legal traffic (except clear/reset).
    // No combinational ready loop: bank ready does not depend on rd_req for
    // this pipeline, which guarantees distinct addresses by construction.
    assign group_valid=s2_valid;
    wire retire=s2_valid && group_ready;
    wire advance=!s2_valid || group_ready;
    // The DDA output registers themselves are the data slot for s0.
    // s0 is replaced only after its read request is accepted; the synchronous
    // BRAM output and s1 metadata then hold together until advance.
    wire read_fire=z_rd_en && z_rd_ready;
    wire s0_ready=!s0_valid || read_fire;
    wire walker_ready=busy && walking && dda_ready && (PIPE_Z_READ ? s0_ready : advance);
    wire candidate=walker_ready && !row_end_pending && (!OPT_TRAVERSAL || !empty_group);
    assign z_rd_en=PIPE_Z_READ ? (s0_valid && advance) : candidate;
    wire launch=PIPE_Z_READ ? candidate : read_fire;
    // Empty groups consume no Z request and no interpolated output slot.
    // Advance the exact DDA even when no pixel group is emitted.
    wire walk_step=(OPT_TRAVERSAL && PIPE_Z_READ) ? walker_ready :
        (launch || (OPT_TRAVERSAL && walker_ready && (empty_group || row_end_pending)));
    assign profile_attr_wait=busy && walking && !dda_ready;
    assign profile_group_launch=launch;
    assign profile_coverage=coverage;
    assign z_rd_addr=PIPE_Z_READ ? s0_addr : group_addr;
    wire [16*LANES-1:0] depth_z=PIPE_Z_READ ? s1_z : dda_z;
    wire [32*LANES-1:0] depth_u=PIPE_Z_READ ? s1_u : dda_u;
    wire [32*LANES-1:0] depth_v=PIPE_Z_READ ? s1_v : dda_v;
    wire [LANES-1:0] depth_mask=PIPE_Z_READ ? s1_mask : dda_mask;
    assign z_wr_en=retire && |pixel_mask;
    assign z_wr_mask=pixel_mask;
    wire [LANES-1:0] depth_pass;
    generate for(i=0;i<LANES;i=i+1)
    begin : Gen_Depth
        wire [15:0] incoming=depth_z[16*i+:16];
        wire [8:0] code=(incoming>=16'h1fe0)?9'd510:incoming[12:4];
        assign depth_pass[i]=depth_mask[i] && code<z_rd_data[16*i+:9];
    end endgenerate
    Incremental_Interpolator_Pipeline #(.LANES(LANES),.EARLY_ATTR(EARLY_ATTR),.OPT_TRAVERSAL(OPT_TRAVERSAL)) u_dda
    (
        .clk(clk),.rst(rst),.init_start(accept_start),.init_valid(usable),
        .area_q32(area_q32),.f_start_bc(F_start_BC),.f_start_ca(F_start_CA),
        .step_x_bc(step_x_BC),.step_x_ca(step_x_CA),.step_y_bc(step_y_BC),.step_y_ca(step_y_CA),
        .align_pixels(xmin[ALIGN_BITS-1:0]),.z0(z0),.z1(z1),.z2(z2),
        .u0(u0),.u1(u1),.u2(u2),.v0(v0),.v1(v1),.v2(v2),
        .interp_start(launch),.lane_enable(coverage),.group_accepted(walk_step),
        .jump_four(jump_four),.init_wide((xmax-$signed({22'd0,aligned_x}))>=4*LANES),
        .next_row(next_row),.last_row(last_row),.ready(dda_ready),
        .pixel_z_lanes(dda_z),.pixel_u_lanes(dda_u),.pixel_v_lanes(dda_v),
        .alpha_lanes(),.beta_lanes(),.gamma_lanes(),.interp_valid(dda_mask),.done(),
        .prep_start(prep_start),.prep_valid(prep_valid),.prep_area(prep_area),
        .prep_f_bc(prep_f_bc),.prep_f_ca(prep_f_ca),.prep_dx_bc(prep_dx_bc),.prep_dx_ca(prep_dx_ca),
        .prep_dy_bc(prep_dy_bc),.prep_dy_ca(prep_dy_ca),.prep_align(prep_align),.prep_done(prep_done),.prep_error(prep_error)
    );
    (* keep = "true" *) wire signed [66:0] step_ab=edge_ab+(dx_ab<<<ALIGN_BITS);
    (* keep = "true" *) wire signed [66:0] jump_ab=edge_ab+(dx_ab<<<(ALIGN_BITS+2));
    (* keep = "true" *) wire signed [66:0] row_next_ab=row_ab+dy_ab;
    (* keep = "true" *) wire signed [66:0] step_bc=edge_bc+(dx_bc<<<ALIGN_BITS);
    (* keep = "true" *) wire signed [66:0] jump_bc=edge_bc+(dx_bc<<<(ALIGN_BITS+2));
    (* keep = "true" *) wire signed [66:0] row_next_bc=row_bc+dy_bc;
    (* keep = "true" *) wire signed [66:0] step_ca=edge_ca+(dx_ca<<<ALIGN_BITS);
    (* keep = "true" *) wire signed [66:0] jump_ca=edge_ca+(dx_ca<<<(ALIGN_BITS+2));
    (* keep = "true" *) wire signed [66:0] row_next_ca=row_ca+dy_ca;
    always @(posedge clk or negedge rst)
    begin
        if(!rst)
        begin
            busy<=0;done<=0;walking<=0;s0_valid<=0;s1_valid<=0;s2_valid<=0;z_fault<=0;
            s0_x<=0;s0_y<=0;s0_addr<=0;s1_z<=0;s1_u<=0;s1_v<=0;s1_mask<=0;
            entered_triangle<=0;row_end_pending<=0;init_pending<=0;
            align_ab_q<=0;align_bc_q<=0;align_ca_q<=0;start_ab_q<=0;start_bc_q<=0;start_ca_q<=0;span_ab<=0;span_bc<=0;span_ca<=0;
            x<=0;y<=0;x_first<=0;x_min<=0;x_max<=0;y_max<=0;row_addr<=0;group_addr<=0;
            row_ab<=0;row_bc<=0;row_ca<=0;edge_ab<=0;edge_bc<=0;edge_ca<=0;
            dx_ab<=0;dx_bc<=0;dx_ca<=0;dy_ab<=0;dy_bc<=0;dy_ca<=0;tl_ab<=0;tl_bc<=0;tl_ca<=0;
            s1_x<=0;s1_y<=0;s1_addr<=0;pixel_x<=0;pixel_y<=0;pixel_mask<=0;pixel_u<=0;pixel_v<=0;
            z_wr_addr<=0;z_wr_data<=0;
        end
        else
        begin
            done<=0;
            if((z_rd_rsp_valid && z_rd_error)||(z_wr_rsp_valid && z_wr_error)||
               (z_wr_en && !z_wr_ready)||(z_wr_en && read_fire && z_wr_addr==z_rd_addr)) z_fault<=1;
            if(accept_start)
            begin
                busy<=usable;walking<=0;init_pending<=usable;done<=!usable;
                entered_triangle<=0;row_end_pending<=0;
                span_ab<=step_x_AB-(step_x_AB<<<(ALIGN_BITS+2));
                span_bc<=step_x_BC-(step_x_BC<<<(ALIGN_BITS+2));
                span_ca<=step_x_CA-(step_x_CA<<<(ALIGN_BITS+2));
                x<=aligned_x;x_first<=aligned_x;y<=ymin[9:0];x_min<=xmin[9:0];x_max<=xmax[9:0];y_max<=ymax[9:0];
                group_addr<=first_addr;row_addr<=first_addr;
                align_ab_q<=align_offset(step_x_AB,xmin[ALIGN_BITS-1:0]);start_ab_q<=F_start_AB;
                align_bc_q<=align_offset(step_x_BC,xmin[ALIGN_BITS-1:0]);start_bc_q<=F_start_BC;
                align_ca_q<=align_offset(step_x_CA,xmin[ALIGN_BITS-1:0]);start_ca_q<=F_start_CA;
                dx_ab<=step_x_AB;dx_bc<=step_x_BC;dx_ca<=step_x_CA;
                dy_ab<=step_y_AB;dy_bc<=step_y_BC;dy_ca<=step_y_CA;
                tl_ab<=is_top_left_AB;tl_bc<=is_top_left_BC;tl_ca<=is_top_left_CA;
            end
            if(init_pending)
            begin
                init_pending<=0;walking<=1;
                row_ab<=start_ab_q-align_ab_q;edge_ab<=start_ab_q-align_ab_q;
                row_bc<=start_bc_q-align_bc_q;edge_bc<=start_bc_q-align_bc_q;
                row_ca<=start_ca_q-align_ca_q;edge_ca<=start_ca_q-align_ca_q;
            end
            if(PIPE_Z_READ && s0_ready)
            begin
                s0_valid<=launch;
                if(launch)
                begin
                    s0_x<=x;s0_y<=y;s0_addr<=group_addr;
                end
            end
            if(advance)
            begin
                s1_valid<=read_fire;
                s2_valid<=s1_valid;
                if(s1_valid)
                begin
                    pixel_x<=s1_x;pixel_y<=s1_y;pixel_mask<=depth_pass;
                    pixel_u<=depth_u;pixel_v<=depth_v;z_wr_addr<=s1_addr;z_wr_data<=depth_z;
                end
                if(read_fire)
                begin
                    s1_x<=PIPE_Z_READ ? s0_x : x;
                    s1_y<=PIPE_Z_READ ? s0_y : y;
                    s1_addr<=PIPE_Z_READ ? s0_addr : group_addr;
                    if(PIPE_Z_READ)
                    begin
                        s1_z<=dda_z;s1_u<=dda_u;s1_v<=dda_v;s1_mask<=dda_mask;
                    end
                end
            end
            if(walk_step)
                begin
                    row_end_pending<=defer_row;
                    if(next_row) entered_triangle<=0;
                    else if(|coverage) entered_triangle<=1;
                    if(!next_row)
                    begin
                        if(jump_four)
                        begin
                            x<=x+4*LANES;group_addr<=group_addr+3'd4;
                            edge_ab<=jump_ab;
                            edge_bc<=jump_bc;
                            edge_ca<=jump_ca;
                        end
                        else
                        begin
                            x<=x+LANES;group_addr<=group_addr+1'b1;
                            edge_ab<=step_ab;
                            edge_bc<=step_bc;
                            edge_ca<=step_ca;
                        end
                    end
                    else if(!last_row)
                    begin
                        x<=x_first;y<=y+1'b1;row_addr<=row_addr+GROUPS_PER_ROW;group_addr<=row_addr+GROUPS_PER_ROW;
                        row_ab<=row_next_ab;row_bc<=row_next_bc;row_ca<=row_next_ca;
                        edge_ab<=row_next_ab;edge_bc<=row_next_bc;edge_ca<=row_next_ca;
                    end
                    else walking<=0;
                end
            // Wait one extra edge after the final write for the BRAM response.
            if(busy && !walking && !init_pending && (!PIPE_Z_READ || !s0_valid) && !s1_valid && !s2_valid)
            begin
                busy<=0;done<=1;
            end
        end
    end
endmodule
