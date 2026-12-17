`timescale 1ns/1ps
// V5.2.8: streaming direto SSRAM -> registradores GPU30.
// Duplo buffer de 224 bits (uma face atual + proxima), sem memoria de geometria.
// Prefetch inicia no inicio do desenho da face atual; nunca modifica face_word
// enquanto ela estiver sendo consumida pelo Vertex Shader.
module Geometry_SSRAM_Stream
#(parameter integer ENABLE_ANIMATION=0, parameter integer FAST_STATIC=0)
(
    input clk,
    input rst_n,
    input model_ready,
    input [4:0] model_select,
    input [13:0] face_index,
    input [13:0] face_count,
    input [19:0] geometry_base_word,
    input render_start,
    output read_req_valid,
    input read_req_ready,
    output [19:0] read_req_addr,
    input read_rsp_valid,
    input [31:0] read_rsp_data,
    output face_valid,
    output [223:0] face_word,
    output fault,
    input [16:0] animation_tick,
    output [127:0] face_pose,
    output face_pose_quad
);
    // Modelo rapido para malhas estaticas (IDs 0..20).
    // IDs 21..24 conservam o caminho de poses original.
    // A mudanca de modelo desativa ambas as rotas e drena pedidos em voo.
    wire legacy_req,legacy_req_ready,legacy_rsp,legacy_valid,legacy_quad,legacy_ready;
    wire [19:0] legacy_addr;
    wire [223:0] legacy_word;
    wire [127:0] legacy_pose;
    reg legacy_fault;
    generate if(FAST_STATIC!=0) begin : Gen_Prefetch
        reg configured;
        reg [4:0] owner_model;
        reg [19:0] owner_base;
        reg [13:0] owner_count;
        reg [4:0] outstanding;
        wire active = configured && model_ready && owner_model==model_select &&
                      owner_base==geometry_base_word && owner_count==face_count;
        wire fast_mode = !(ENABLE_ANIMATION!=0 && model_select>=21);
        wire fast_active = active && fast_mode;
        assign legacy_ready = active && !fast_mode;
        assign legacy_req_ready = legacy_ready && read_req_ready;
        assign legacy_rsp = legacy_ready && read_rsp_valid && outstanding!=0;
        reg [13:0] issue_face, pop_face, head_index;
        reg [2:0] issue_word, rsp_word;
        reg [191:0] partial;
        reg [4:0] wr_ptr, rd_ptr;
        reg [5:0] reserved, complete_count;
        reg head_valid, fast_fault;
        // RAM de 32 faces, com leitura sincrona e sem reset do payload.
        // Uma face e reservada ANTES de emitir sua primeira palavra.
        (* ramstyle = "M9K" *) reg [223:0] queue_mem [0:31];
        reg [223:0] head_word;
        wire [20:0] logical_full = {1'b0,owner_base} +
            {4'd0,issue_face,3'b0} - {7'd0,issue_face} + {18'd0,issue_word};
        wire [19:0] fast_addr;
        wire addr_valid;
        Asset_Address_Map u_prefetch_map(.logical_word(logical_full[19:0]),
            .physical_word(fast_addr),.valid(addr_valid));
        wire issue_possible = fast_active && !fast_fault && issue_face<owner_count &&
                              (issue_word!=0 || reserved<32);
        wire fast_req = issue_possible && logical_full<21'hC0000 && addr_valid;
        assign read_req_valid = fast_mode ? fast_req : (legacy_ready && legacy_req);
        assign read_req_addr = fast_mode ? fast_addr : legacy_addr;
        wire send = read_req_valid && read_req_ready;
        wire receive = read_rsp_valid && outstanding!=0;
        wire fast_send = send && fast_active;
        wire fast_receive = receive && fast_active;
        wire push = fast_receive && rsp_word==6;
        wire consume = fast_active && head_valid && head_index==face_index && render_start;
        wire pop = fast_active && complete_count!=0 && (!head_valid || consume);
        wire reserve_face = fast_send && issue_word==0;
        wire end_frame = consume && head_index+14'd1==owner_count;
        assign face_valid = fast_mode ? (fast_active && head_valid && head_index==face_index) : legacy_valid;
        assign face_word = fast_mode ? head_word : legacy_word;
        assign face_pose = fast_mode ? 128'd0 : legacy_pose;
        assign face_pose_quad = fast_mode ? 1'b0 : legacy_quad;
        assign fault = fast_mode ? fast_fault : legacy_fault;
        // Do not reset RAM contents: validity and credits delimit initialized words.
        always @(posedge clk)
        begin
            if (push) queue_mem[wr_ptr]<={read_rsp_data,partial};
            if (pop) head_word<=queue_mem[rd_ptr];
        end
        always @(posedge clk or negedge rst_n)
        begin
            if (!rst_n)
            begin
                configured<=0;owner_model<=0;owner_base<=0;owner_count<=0;outstanding<=0;
                issue_face<=0;pop_face<=0;head_index<=0;issue_word<=0;rsp_word<=0;partial<=0;
                wr_ptr<=0;rd_ptr<=0;reserved<=0;complete_count<=0;head_valid<=0;fast_fault<=0;
            end
            else
            begin
                case ({send,receive})
                    2'b10: outstanding<=outstanding+1'b1;
                    2'b01: outstanding<=outstanding-1'b1;
                    default: outstanding<=outstanding;
                endcase
                if (!active)
                begin
                    configured<=0;
                    issue_face<=face_index;pop_face<=face_index;head_index<=0;
                    issue_word<=0;rsp_word<=0;partial<=0;wr_ptr<=0;rd_ptr<=0;
                    reserved<=0;complete_count<=0;head_valid<=0;fast_fault<=0;
                    if (model_ready && outstanding==0)
                    begin
                        configured<=1;owner_model<=model_select;owner_base<=geometry_base_word;owner_count<=face_count;
                    end
                end
                else if (fast_mode)
                begin
                    if (issue_possible && (logical_full>=21'hC0000 || !addr_valid)) fast_fault<=1;
                    if (fast_send)
                    begin
                        if (issue_word==6) begin issue_word<=0;issue_face<=issue_face+1'b1;end
                        else issue_word<=issue_word+1'b1;
                    end
                    if (fast_receive)
                    begin
                        if (rsp_word==6) begin rsp_word<=0;wr_ptr<=wr_ptr+1'b1;end
                        else begin partial[32*rsp_word+:32]<=read_rsp_data;rsp_word<=rsp_word+1'b1;end
                    end
                    case ({reserve_face,consume})
                        2'b10: reserved<=reserved+1'b1;
                        2'b01: reserved<=reserved-1'b1;
                        default: reserved<=reserved;
                    endcase
                    case ({push,pop})
                        2'b10: complete_count<=complete_count+1'b1;
                        2'b01: complete_count<=complete_count-1'b1;
                        default: complete_count<=complete_count;
                    endcase
                    if (consume) head_valid<=0;
                    if (pop)
                    begin
                        head_valid<=1;head_index<=pop_face;pop_face<=pop_face+1'b1;rd_ptr<=rd_ptr+1'b1;
                    end
                    // Last face consumed: begin prefetch of next frame during drain/VBlank.
                    if (end_frame)
                    begin
                        issue_face<=0;pop_face<=0;issue_word<=0;rsp_word<=0;
                        reserved<=0;complete_count<=0;head_valid<=0;wr_ptr<=0;rd_ptr<=0;
                    end
                end
            end
        end
    end else begin : Gen_Serial
        assign legacy_ready=model_ready;
        assign legacy_req_ready=read_req_ready;
        assign legacy_rsp=read_rsp_valid;
        assign read_req_valid=legacy_req;
        assign read_req_addr=legacy_addr;
        assign face_valid=legacy_valid;
        assign face_word=legacy_word;
        assign face_pose=legacy_pose;
        assign face_pose_quad=legacy_quad;
        assign fault=legacy_fault;
    end endgenerate
    localparam ST_IDLE=3'd0, ST_REQUEST=3'd1, ST_RESPONSE=3'd2, ST_LOOKUP=3'd3, ST_ADDR=3'd4, ST_POSE_REQ=3'd5, ST_POSE_RSP=3'd6;
    reg [2:0] state;
    reg [13:0] fetch_face;
    reg [2:0] fetch_word;
    reg [191:0] accumulator;
    reg slot_a_valid, slot_b_valid;
    reg [13:0] slot_a_index, slot_b_index;
    reg [223:0] slot_a_word, slot_b_word;
    reg [127:0] slot_a_pose,slot_b_pose,pose_cache,pose_accum;
    reg slot_a_quad,slot_b_quad,cache_quad,pose_quad;
    reg cache_valid;
    reg [9:0] cache_group;
    reg [223:0] pending_face;
    reg [19:0] pose_base;
    reg [1:0] pose_word;
    wire [19:0] track_addr;
    wire track_valid,track_quad,track_fault;
    wire [127:0] pose_complete = pose_quad ? {64'd0,read_rsp_data,pose_accum[31:0]} : {read_rsp_data,pose_accum[95:0]};
    generate if(ENABLE_ANIMATION!=0) begin : g_track
        Animation_Track_Address u_track(.clk(clk),.rst_n(rst_n),.start(state==ST_LOOKUP),
         .model_id(model_select),.group_id(pending_face[223:214]),.tick(animation_tick),
         .valid(track_valid),.addr(track_addr),.quad_mode(track_quad),.fault(track_fault));
    end else begin : g_no_track
        assign track_valid=0;assign track_addr=0;assign track_quad=0;assign track_fault=0;
    end endgenerate
    task store_face;
        input [223:0] word_in;
        input [127:0] pose_in;
        input quad_in;
        begin
            if (!slot_a_valid || slot_a_index != face_index)
            begin
                slot_a_word<=word_in;slot_a_index<=fetch_face;slot_a_valid<=1'b1;
                slot_a_pose<=pose_in;slot_a_quad<=quad_in;
            end
            else
            begin
                slot_b_word<=word_in;slot_b_index<=fetch_face;slot_b_valid<=1'b1;
                slot_b_pose<=pose_in;slot_b_quad<=quad_in;
            end
            state<=ST_IDLE;
        end
    endtask
    reg [4:0] current_model;
    reg [19:0] current_base;
    wire hit_a = slot_a_valid && slot_a_index == face_index;
    wire hit_b = slot_b_valid && slot_b_index == face_index;
    wire [13:0] next_face = face_index + 14'd1;
    wire next_cached = (slot_a_valid && slot_a_index == next_face) ||
                       (slot_b_valid && slot_b_index == next_face);
    wire [20:0] word_addr_full = {1'b0,geometry_base_word} +
                                {7'd0,fetch_face,3'b0} -
                                {7'd0,fetch_face} + {18'd0,fetch_word};
    assign legacy_req = (state == ST_REQUEST || state == ST_POSE_REQ) && legacy_ready;
    wire [19:0] word_addr_mapped;
    wire word_addr_valid;
    Asset_Address_Map u_geometry_map
    (
        .logical_word(state==ST_POSE_REQ ? pose_base+{18'd0,pose_word} : word_addr_full[19:0]),
        .physical_word(word_addr_mapped),.valid(word_addr_valid)
    );
    assign legacy_addr = word_addr_mapped;
    assign legacy_valid = legacy_ready && (face_index < face_count) &&
                        (hit_a || hit_b);
    assign legacy_word = hit_a ? slot_a_word :
                       (hit_b ? slot_b_word : 224'd0);
    assign legacy_pose = hit_a ? slot_a_pose : slot_b_pose;
    assign legacy_quad = hit_a ? slot_a_quad : slot_b_quad;
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            state <= ST_IDLE;
            fetch_face <= 14'd0;
            fetch_word <= 3'd0;
            accumulator <= 192'd0;
            slot_a_valid <= 1'b0;
            slot_b_valid <= 1'b0;
            slot_a_index <= 14'd0;
            slot_b_index <= 14'd0;
            slot_a_word <= 224'd0;
            slot_b_word <= 224'd0;
            current_model <= 5'd0;
            current_base <= 20'd0;
            legacy_fault <= 1'b0;
            slot_a_pose<=0;slot_b_pose<=0;slot_a_quad<=0;slot_b_quad<=0;pose_cache<=0;pose_accum<=0;cache_quad<=0;pose_quad<=0;cache_valid<=0;cache_group<=0;pending_face<=0;pose_base<=0;pose_word<=0;
        end
        else if (!legacy_ready || model_select != current_model ||
                 geometry_base_word != current_base)
        begin
            // Ao mudar o modelo, invalidar ambos os slots, incluindo prefetch.
            // O arbiter de leitura drena qualquer resposta da transacao anterior.
            state <= ST_IDLE;
            slot_a_valid <= 1'b0;
            slot_b_valid <= 1'b0;
            fetch_word <= 3'd0;
            cache_valid<=0;
            current_model <= model_select;
            current_base <= geometry_base_word;
            legacy_fault <= 1'b0;
        end
        else
        begin
            case (state)
                ST_IDLE:
                begin
                    if (face_index >= face_count)
                    begin
                        if (render_start)
                            legacy_fault <= 1'b1;
                    end
                    else if (!hit_a && !hit_b)
                    begin
                        fetch_face <= face_index;
                        fetch_word <= 3'd0;
                        state <= ST_REQUEST;
                    end
                    else if (render_start && next_face < face_count && !next_cached)
                    begin
                        // Busca a proxima face enquanto o raster trabalha.
                        fetch_face <= next_face;
                        fetch_word <= 3'd0;
                        state <= ST_REQUEST;
                    end
                end
                ST_REQUEST:
                begin
                    if (word_addr_full > 21'hBFFFF || !word_addr_valid)
                    begin
                        legacy_fault <= 1'b1;
                        state <= ST_IDLE;
                    end
                    else if (legacy_req_ready)
                        state <= ST_RESPONSE;
                end
                ST_RESPONSE:
                begin
                    if (legacy_rsp)
                    begin
                        if (fetch_word == 3'd6)
                        begin
                            if(ENABLE_ANIMATION!=0 && model_select>=5'd21 && read_rsp_data[31:22]!=0)
                            begin
                                if(cache_valid && cache_group==read_rsp_data[31:22])
                                    store_face({read_rsp_data,accumulator},pose_cache,cache_quad);
                                else
                                begin
                                    pending_face<={read_rsp_data,accumulator};state<=ST_LOOKUP;
                                end
                            end
                            else store_face({read_rsp_data,accumulator},128'd0,1'b0);
                        end
                        else
                        begin
                            accumulator[32*fetch_word +: 32] <= read_rsp_data;
                            fetch_word <= fetch_word + 3'd1;
                            state <= ST_REQUEST;
                        end
                    end
                end
                ST_LOOKUP: state<=ST_ADDR;
                ST_ADDR:
                begin
                    if(track_valid)
                    begin
                        if(track_fault) begin legacy_fault<=1;state<=ST_IDLE;end
                        else begin pose_base<=track_addr;pose_quad<=track_quad;pose_word<=0;pose_accum<=0;state<=ST_POSE_REQ;end
                    end
                end
                ST_POSE_REQ:
                begin
                    if(!word_addr_valid) begin legacy_fault<=1;state<=ST_IDLE;end
                    else if(legacy_req_ready)state<=ST_POSE_RSP;
                end
                ST_POSE_RSP:
                begin
                    if(legacy_rsp)
                    begin
                        if(pose_word==(pose_quad?2'd1:2'd3))
                        begin
                            pose_cache<=pose_complete;cache_group<=pending_face[223:214];cache_quad<=pose_quad;cache_valid<=1;
                            store_face(pending_face,pose_complete,pose_quad);
                        end
                        else begin pose_accum[32*pose_word +:32]<=read_rsp_data;pose_word<=pose_word+1'b1;state<=ST_POSE_REQ;end
                    end
                end
                default: state<=ST_IDLE;
            endcase
        end
    end
endmodule
