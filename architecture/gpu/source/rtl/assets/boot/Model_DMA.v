`timescale 1ns/1ps
// V5.2.8: le 4 campos de descritor, MAS SO COPIA 4096 words DE TEXTURA.
// A geometria fica integralmente na SSRAM e sera lida sob demanda.
// Maximo um READ SSRAM em voo. Nao altera caches antes de validar descritores.
// FIFO CDC do Asset_System recebe req_addr e devolve rsp_data.
module Model_DMA
#(parameter integer ENABLE_BENCHMARK=0, parameter [19:0] SSRAM_BASE_WORD = 20'h20000)
(
    input clk,
    input rst_n,
    input start,
    input [4:0] model_id,
    input benchmark_mode,
    input [19:0] asset_words,
    output read_req_valid,
    input read_req_ready,
    output [19:0] read_req_addr,
    input read_rsp_valid,
    input [31:0] read_rsp_data,
    output geom_wr_en,
    output [13:0] geom_wr_addr,
    output [223:0] geom_wr_data,
    output tex_wr_en,
    output [11:0] tex_wr_addr,
    output [31:0] tex_wr_data,
    output reg done,
    output reg fault,
    output reg busy,
    output reg [13:0] loaded_face_count,
    output reg [19:0] geometry_base_word
);
    localparam ST_IDLE = 4'd0,
               ST_DESC_REQ = 4'd1,
               ST_DESC_WAIT = 4'd2,
               ST_TEX_REQ = 4'd5,
               ST_TEX_WAIT = 4'd6,
               ST_DONE = 4'd7,
               ST_FAULT = 4'd8;
    reg [3:0] state;
    reg [4:0] active_model;
    reg [1:0] desc_field;
    reg [19:0] geom_offset, tex_offset;
    reg descriptor_malformed;
    reg [13:0] face_count;
    reg [11:0] tex_idx;
    wire [19:0] descriptor_addr;
    wire descriptor_valid;
    wire use_benchmark = (ENABLE_BENCHMARK != 0) && benchmark_mode;
    wire [4:0] model_limit = use_benchmark ? 5'd10 : 5'd25;
    wire [19:0] descriptor_end = use_benchmark ? 20'd44 : 20'd104;
    wire [31:0] payload_limit = use_benchmark ? {12'd0,asset_words} : 32'd786432;
    Model_Catalog #(.ENABLE_BENCHMARK(ENABLE_BENCHMARK)) u_catalog
    (
        .model_id(active_model), .benchmark_mode(benchmark_mode),
        .field_id(desc_field),
        .descriptor_addr(descriptor_addr),
        .model_id_valid(descriptor_valid)
    );
    wire [19:0] tex_logical = tex_offset + {8'd0,tex_idx};
    wire [19:0] tex_address;
    wire tex_address_valid;
    Asset_Address_Map u_texture_map
    (
        .logical_word(tex_logical),.physical_word(tex_address),
        .valid(tex_address_valid)
    );
    assign read_req_valid = (state == ST_DESC_REQ) || (state == ST_TEX_REQ);
    assign read_req_addr = (state == ST_DESC_REQ) ? descriptor_addr : tex_address;
    // Compatibilidade com interfaces antigas: nunca usa a BRAM de geometria.
    assign geom_wr_en = 1'b0;
    assign geom_wr_addr = 14'd0;
    assign geom_wr_data = 224'd0;
    assign tex_wr_en = (state == ST_TEX_WAIT) && read_rsp_valid;
    assign tex_wr_addr = tex_idx;
    assign tex_wr_data = read_rsp_data;

    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            state <= ST_IDLE;
            active_model <= 5'd0;
            desc_field <= 2'd0;
            geom_offset <= 20'd0;
            tex_offset <= 20'd0;
            face_count <= 14'd0;
            descriptor_malformed <= 1'b0;
            tex_idx <= 12'd0;
            done <= 1'b0;
            fault <= 1'b0;
            busy <= 1'b0;
            loaded_face_count <= 14'd0;
            geometry_base_word <= 20'd0;
        end
        else
        begin
            done <= 1'b0;
            case (state)
                ST_IDLE:
                begin
                    busy <= 1'b0;
                    if (start)
                    begin
                        if (model_id >= model_limit || !descriptor_valid)
                        begin
                            state <= ST_FAULT;
                            fault <= 1'b1;
                        end
                        else
                        begin
                            active_model <= model_id;
                            desc_field <= 2'd0;
                            descriptor_malformed <= 1'b0;
                            busy <= 1'b1;
                            state <= ST_DESC_REQ;
                        end
                    end
                end
                ST_DESC_REQ:
                begin
                    if (read_req_ready)
                        state <= ST_DESC_WAIT;
                end
                ST_DESC_WAIT:
                begin
                    if (read_rsp_valid)
                    begin
                        case (desc_field)
                            2'd0: begin
                                geom_offset <= read_rsp_data[19:0];
                                if (read_rsp_data[31:20] != 0)
                                    descriptor_malformed <= 1'b1;
                            end
                            2'd1: begin
                                face_count <= read_rsp_data[13:0];
                                if (read_rsp_data[31:14] != 0)
                                    descriptor_malformed <= 1'b1;
                            end
                            2'd2: begin
                                tex_offset <= read_rsp_data[19:0];
                                if (read_rsp_data[31:20] != 0)
                                    descriptor_malformed <= 1'b1;
                            end
                            default: begin end
                        endcase
                        if (desc_field == 2'd3)
                        begin
                            if (descriptor_malformed ||
                                (face_count == 14'd0) || (face_count > (use_benchmark ? 14'd15000 : 14'd9024)) ||
                                geom_offset < descriptor_end || tex_offset < descriptor_end ||
                                (({12'd0,geom_offset} + ({18'd0,face_count} * 32'd7)) > payload_limit) ||
                                (({12'd0,tex_offset} + 32'd4096) > payload_limit))
                            begin
                                fault <= 1'b1;
                                state <= ST_FAULT;
                            end
                            else
                            begin
                                loaded_face_count <= face_count;
                                geometry_base_word <= geom_offset;
                                tex_idx <= 12'd0;
                                state <= ST_TEX_REQ;
                            end
                        end
                        else
                        begin
                            desc_field <= desc_field + 1'b1;
                            state <= ST_DESC_REQ;
                        end
                    end
                end
                ST_TEX_REQ:
                begin
                    if (read_req_ready)
                        state <= ST_TEX_WAIT;
                end
                ST_TEX_WAIT:
                begin
                    if (read_rsp_valid)
                    begin
                        if (tex_idx == 12'd4095)
                            state <= ST_DONE;
                        else
                        begin
                            tex_idx <= tex_idx + 1'b1;
                            state <= ST_TEX_REQ;
                        end
                    end
                end
                ST_DONE:
                begin
                    done <= 1'b1;
                    busy <= 1'b0;
                    state <= ST_IDLE;
                end
                ST_FAULT:
                begin
                    busy <= 1'b0;
                end
                default: state <= ST_FAULT;
            endcase
        end
    end
endmodule
