// Pipeline elastico entre triangulos, com bancos de dados exclusivos.
// Separa a FSM do datapath e fornece enables de captura para bancos de registradores.
// FSM principal da GPU
module GPU_Command_Controller #(parameter integer EARLY_ATTR=0, parameter integer OVERLAP_CLEAR=0)
    (
        input clk,
        input rst,
        input clear_frame,
        input start,
        input z_ready,
        input fb_ready,
        input z_clear_busy,
        input fb_clear_busy,
        input vertex_done,
        input vertex_valid,
        input vertex_invalid_z,
        input vertex_overflow,
        input vertex_div_zero,
        input setup_done,
        input setup_valid,
        input raster_done,
        input pixel_stage_valid,
        input pixel_busy,
        input pixel_stage_ready,
        output ready,
        output busy,
        output reg done,
        output reg draw_valid,
        output vertex_start,
        output setup_start,
        output raster_start,
        output z_clear_start,
        output fb_clear_start,
        output rs_group_ready,
        output capture_input,
        output capture_vertex,
        output capture_packet,
        output packet_setup_valid,
        output profile_drain,
        output profile_overlap,
        input attr_done, input attr_error,
        output attr_start, output capture_raster, output attr_packet_valid,
        output profile_attr_active
    );

        localparam [2:0] EMPTY=0, START=1, RUN=2, HOLD=3, DRAIN=4;
        localparam [1:0] CLEAR_IDLE=0, CLEAR_START=1, CLEAR_WAIT=2;
        reg [2:0] v_state, s_state, a_state, r_state;
        reg [1:0] clear_state;
        reg frame_initialized, v_good, s_input_good, s_good, a_good, r_good;
        wire vertex_accepted = vertex_valid && !vertex_invalid_z &&
                               !vertex_overflow && !vertex_div_zero;
        wire idle = v_state==EMPTY && s_state==EMPTY && a_state==EMPTY && r_state==EMPTY;
        assign busy = !idle || clear_state!=CLEAR_IDLE;
        // Input bank remains owned by VS until its result is transferred.
        // FB readiness is only a prerequisite for the initial clear, not for
        // every new triangle. The raster/pixel handshake handles backpressure.
        wire raster_allowed=clear_state==CLEAR_IDLE && z_ready;
        assign ready = frame_initialized && (OVERLAP_CLEAR || raster_allowed) &&
                       !clear_frame && v_state==EMPTY;
        assign capture_input = start && ready;
        assign vertex_start = v_state==START;
        assign setup_start = s_state==START && s_input_good;
        assign raster_start = r_state==START;
        assign capture_vertex = v_state==HOLD && s_state==EMPTY;
        assign capture_packet = s_state==HOLD && (EARLY_ATTR ? a_state==EMPTY : (r_state==EMPTY && raster_allowed));
        assign attr_start = EARLY_ATTR && a_state==START;
        assign capture_raster = EARLY_ATTR ? (a_state==HOLD && r_state==EMPTY && raster_allowed) : capture_packet;
        assign attr_packet_valid = EARLY_ATTR ? a_good : s_good;
        assign profile_attr_active = EARLY_ATTR && (a_state==START || a_state==RUN);
        assign packet_setup_valid = s_good;
        assign z_clear_start = clear_state==CLEAR_START;
        assign fb_clear_start = clear_state==CLEAR_START;
        assign rs_group_ready = r_state==RUN && pixel_stage_ready;
        assign profile_drain = r_state==DRAIN;
        assign profile_overlap = ((v_state!=EMPTY)&&(s_state!=EMPTY)) ||
                                 ((v_state!=EMPTY)&&(r_state!=EMPTY)) ||
                                 ((s_state!=EMPTY)&&(r_state!=EMPTY)) ||
                                 ((a_state!=EMPTY)&&((v_state!=EMPTY)||(s_state!=EMPTY)||(r_state!=EMPTY)));

        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        v_state<=EMPTY; s_state<=EMPTY; a_state<=EMPTY; r_state<=EMPTY;
                        clear_state<=CLEAR_IDLE; frame_initialized<=0;
                        v_good<=0; s_input_good<=0; s_good<=0; a_good<=0; r_good<=0;
                        done<=0; draw_valid<=0;
                    end
                else
                    begin
                        done<=0;
                        case (clear_state)
                            CLEAR_IDLE:
                                if (clear_frame && idle)
                                    begin frame_initialized<=OVERLAP_CLEAR!=0; clear_state<=CLEAR_START; end
                            CLEAR_START: clear_state<=CLEAR_WAIT;
                            CLEAR_WAIT:
                                if (!z_clear_busy && !fb_clear_busy)
                                    begin frame_initialized<=1; clear_state<=CLEAR_IDLE; end
                            default: clear_state<=CLEAR_IDLE;
                        endcase
                        case (v_state)
                            EMPTY: if (capture_input) v_state<=START;
                            START: v_state<=RUN;
                            RUN: if (vertex_done)
                                begin v_good<=vertex_accepted; v_state<=HOLD; end
                            HOLD: if (capture_vertex) v_state<=EMPTY;
                            default: v_state<=EMPTY;
                        endcase
                        case (s_state)
                            EMPTY: if (capture_vertex)
                                begin s_input_good<=v_good; s_state<=START; end
                            START:
                                if (s_input_good) s_state<=RUN;
                                else begin s_good<=0; s_state<=HOLD; end
                            RUN: if (setup_done)
                                begin s_good<=setup_valid; s_state<=HOLD; end
                            HOLD: if (capture_packet) s_state<=EMPTY;
                            default: s_state<=EMPTY;
                        endcase
                        if (EARLY_ATTR)
                        begin
                            case (a_state)
                                EMPTY: if (capture_packet) begin a_good<=s_good; a_state<=START; end
                                START: a_state<=RUN;
                                RUN: if (attr_done) begin a_good<=a_good && !attr_error; a_state<=HOLD; end
                                HOLD: if (capture_raster) a_state<=EMPTY;
                                default: a_state<=EMPTY;
                            endcase
                        end
                        case (r_state)
                            EMPTY: if (capture_raster)
                                begin r_good<=attr_packet_valid; r_state<=START; end
                            START: r_state<=RUN;
                            RUN: if (raster_done) r_state<=DRAIN;
                            DRAIN: if (!pixel_stage_valid && !pixel_busy)
                                begin
                                    draw_valid<=r_good;
                                    done<=1;
                                    r_state<=EMPTY;
                                end
                            default: r_state<=EMPTY;
                        endcase
                    end
            end
endmodule
