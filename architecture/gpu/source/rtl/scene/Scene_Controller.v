`timescale 1ns/1ps

// Controla os quadros da piramide; AUTO_REPEAT=1 repete as voltas indefinidamente.
// O indice theta e Q0.10 de uma volta: 0..1023. 128 frames * 8 = 1024.
// Limpeza do framebuffer/Z-buffer uma vez por frame, depois SEIS triangulos.
module Scene_Controller
    #(
        parameter integer ENABLE_BENCHMARK = 0,
        parameter integer FRAME_COUNT = 128,
        parameter [9:0] THETA_STEP = 10'd8,
        parameter integer WAIT_FOR_SWAP = 0,
        parameter integer AUTO_REPEAT = 0, // padrao legado: para ao terminar
        parameter integer LIVE_CONTROLS = 0,
        parameter integer TIME_ROTATION_ENABLE = 0,
        // 30 MHz / 117188 / 1024 = 0,249999 volta/s (~4 segundos/volta).
        parameter integer ANGLE_TICK_CYCLES = 117188,
        parameter signed [31:0] CAMERA_Z_INIT_Q16 = 32'sh0008_0000,
        parameter signed [31:0] Z_STEP_Q16 = 32'sh0000_8000, // 0,5
        parameter signed [31:0] Z_MIN_Q16 = 32'sh0004_0000,
        parameter signed [31:0] Z_MAX_Q16 = 32'sh0010_0000,
        parameter integer ROTATE_Y_INIT = 1,
        parameter integer USE_CATALOG = 0,
        parameter integer EXTENDED_CONTROLS = 0,
        parameter integer PIPELINED_SUBMIT = 0,
        parameter integer OVERLAP_CLEAR = 0
    )
    (
        input clk,
        input rst,
        input start_run,
        input gpu_ready,
        input gpu_done,
        input gpu_busy,
        input frame_swapped,
        input zoom_out_pulse,
        input zoom_in_pulse,
        input toggle_axis_pulse,
        input toggle_model_pulse,
        input reverse_models,
        input speed_mode,
        input benchmark_mode,
        input model_ready,
        input geometry_ready,
        input [13:0] catalog_face_count,
        output reg signed [31:0] camera_z_live,
        output reg rotate_y_live,
        output gpu_clear_frame,
        output gpu_start,
        output [13:0] face_index,
        output reg [4:0] model_select_active,
        output [9:0] theta,
        output [7:0] frame_index,
        output frame_done,
        output reg rotation_done,
        output running,
        output [2:0] profile_scene_events
    );

        localparam [3:0] ST_IDLE           = 4'd0,
                         ST_CLEAR_PULSE    = 4'd1,
                         ST_WAIT_CLEAR     = 4'd2,
                         ST_WAIT_READY     = 4'd3,
                         ST_DRAW_PULSE     = 4'd4,
                         ST_DRAW_WAIT      = 4'd5,
                         ST_FRAME_DONE     = 4'd6,
                         ST_FINISHED       = 4'd7,
                         ST_WAIT_MODEL     = 4'd8;

        reg [3:0] state;
        localparam integer ANGLE_TICK_WIDTH = (ANGLE_TICK_CYCLES < 2) ? 1 : $clog2(ANGLE_TICK_CYCLES);
        reg [9:0] theta_reg;
        // Tempo angular independente de GPU_DONE, FPS e frame_swapped.
        reg [9:0] time_theta;
        reg [ANGLE_TICK_WIDTH-1:0] angle_tick_counter;
        reg [13:0] face_reg;
        reg [4:0] requested_model;
        reg [7:0] frame_reg;
        reg signed [31:0] requested_z;
        reg requested_axis_y;
        // V581: quarter-step angular phase. Default 4 = V580 speed.
        reg [11:0] phase_q2, mechanical_phase_q2;
        reg [31:0] legacy_speed, mechanical_speed;
        reg signed [31:0] mechanical_z;
        wire use_benchmark = (ENABLE_BENCHMARK != 0) && benchmark_mode;
        wire [4:0] last_model = use_benchmark ? 5'd9 : 5'd24;
        wire mechanical = EXTENDED_CONTROLS != 0 && (use_benchmark || (model_select_active >= 5'd21 && model_select_active <= 5'd23));
        wire next_mechanical = use_benchmark || (requested_model >= 5'd21 && requested_model <= 5'd23);
        wire model_change = requested_model != model_select_active;
        wire [31:0] speed = mechanical ? mechanical_speed : legacy_speed;
        wire [11:0] active_phase = mechanical ? mechanical_phase_q2 : phase_q2;
        wire [12:0] phase_sum = {1'b0,active_phase} + {1'b0,speed[11:0]};
        // Safe camera range for the three animated dioramas (Q16.16).
        // Keep the legacy signed Z range unchanged for IDs 0..20.
        wire signed [31:0] mechanical_z_min = use_benchmark ? 32'sd245760 : (model_select_active == 5'd23) ?
             32'sd294912 : 32'sd245760; // 4.5 backhoe, 3.75 clock/engine
        localparam signed [31:0] MECH_Z_MAX = 32'sh7fff_ffff;
        function signed [31:0] mechanical_default_z;
            input [4:0] id;
            begin
                case (id)
                    5'd21: mechanical_default_z = 32'sd314573;
                    5'd22: mechanical_default_z = 32'sd301466;
                    default: mechanical_default_z = 32'sd419430;
                endcase
            end
        endfunction

        assign gpu_clear_frame = (state == ST_CLEAR_PULSE);
        wire face_available = (USE_CATALOG == 0) || (geometry_ready && model_ready);
        assign gpu_start = (state == ST_DRAW_PULSE ||
                           (PIPELINED_SUBMIT != 0 && state == ST_WAIT_READY)) && gpu_ready && face_available;
        wire last_face = (USE_CATALOG != 0) ? (face_reg + 14'd1 == catalog_face_count) :
            (face_reg == (model_select_active == 3'd0 ? 10'd5 : model_select_active == 3'd1 ? 10'd55 :
                model_select_active == 3'd2 ? 10'd91 : model_select_active == 3'd3 ? 10'd259 : 10'd959));
        assign profile_scene_events = {state == ST_FRAME_DONE && !frame_swapped,
            state == ST_WAIT_READY && face_available && !gpu_ready,
            state == ST_WAIT_READY && gpu_ready && !face_available};
        assign face_index = face_reg;
        assign theta = theta_reg;
        assign frame_index = frame_reg;
        assign frame_done = (state == ST_FRAME_DONE);
        assign running = (state != ST_IDLE) && (state != ST_FINISHED);

        always @(posedge clk or negedge rst)
            begin
                if (!rst)
                    begin
                        state <= ST_IDLE;
                        theta_reg <= 10'd0;
                        time_theta <= 10'd0;
                        phase_q2 <= 12'd0;
                        mechanical_phase_q2 <= 12'd0;
                        legacy_speed <= 32'd4;
                        mechanical_speed <= 32'd0;
                        mechanical_z <= 32'sd314573;
                        angle_tick_counter <= 32'd0;
                        face_reg <= 14'd0;
                        frame_reg <= 8'd0;
                        rotation_done <= 1'b0;
                        requested_z <= CAMERA_Z_INIT_Q16;
                        camera_z_live <= CAMERA_Z_INIT_Q16;
                        requested_axis_y <= (ROTATE_Y_INIT != 0);
                        requested_model <= 5'd0;
                        model_select_active <= 5'd0;
                        rotate_y_live <= (ROTATE_Y_INIT != 0);
                    end
                else
                    begin
                        // Avanco por TEMPO REAL (clock GPU), mesmo se o raster demora
                        // mais em objetos proximos, ou se o swap aguarda o VBlank.
                        // O angulo efetivo theta_reg permanece congelado por quadro.
                        if (TIME_ROTATION_ENABLE != 0)
                            begin
                                rotation_done <= 1'b0;
                                if (state != ST_IDLE && state != ST_FINISHED)
                                    begin
                                        if (angle_tick_counter == ANGLE_TICK_CYCLES - 1)
                                            begin
                                                angle_tick_counter <= 32'd0;
                                                if (EXTENDED_CONTROLS != 0)
                                                    begin
                                                        if (mechanical)
                                                            mechanical_phase_q2 <= phase_sum[11:0];
                                                        else if (model_select_active != 5'd24)
                                                            phase_q2 <= phase_sum[11:0];
                                                        if (model_select_active != 5'd24 && (phase_sum[12] || (|speed[31:12])))
                                                            rotation_done <= 1'b1;
                                                    end
                                                else
                                                    begin
                                                        time_theta <= time_theta + 10'd1;
                                                        if (time_theta == 10'd1023)
                                                            rotation_done <= 1'b1;
                                                    end
                                            end
                                        else
                                            angle_tick_counter <= angle_tick_counter + 32'd1;
                                    end
                            end
                        // Eventos sao acumulados mesmo durante a rasterizacao.
                        // Apenas ST_FRAME_DONE confirma a configuracao para o proximo quadro.
                        if (LIVE_CONTROLS != 0)
                            begin
                                if (EXTENDED_CONTROLS != 0 && model_select_active == 5'd24)
                                    begin
                                        // The closing card stays fixed; no camera/speed edits.
                                    end
                                else if (EXTENDED_CONTROLS != 0 && speed_mode)
                                    begin
                                        if (zoom_in_pulse && !zoom_out_pulse)
                                            begin
                                                if (mechanical && mechanical_speed != 32'hffff_ffff)
                                                    mechanical_speed <= mechanical_speed + 32'd1;
                                                else if (!mechanical && legacy_speed != 32'hffff_ffff)
                                                    legacy_speed <= legacy_speed + 32'd1;
                                            end
                                        else if (zoom_out_pulse && !zoom_in_pulse)
                                            begin
                                                if (mechanical && mechanical_speed != 32'd0)
                                                    mechanical_speed <= mechanical_speed - 32'd1;
                                                else if (!mechanical && legacy_speed != 32'd0)
                                                    legacy_speed <= legacy_speed - 32'd1;
                                            end
                                    end
                                else if (mechanical)
                                    begin
                                        if (zoom_out_pulse && !zoom_in_pulse)
                                            begin
                                                if (mechanical_z >= MECH_Z_MAX - Z_STEP_Q16)
                                                    mechanical_z <= MECH_Z_MAX;
                                                else
                                                    mechanical_z <= mechanical_z + Z_STEP_Q16;
                                            end
                                        else if (zoom_in_pulse && !zoom_out_pulse)
                                            begin
                                                if (mechanical_z <= mechanical_z_min + Z_STEP_Q16)
                                                    mechanical_z <= mechanical_z_min;
                                                else
                                                    mechanical_z <= mechanical_z - Z_STEP_Q16;
                                            end
                                    end
                                else if (zoom_out_pulse && !zoom_in_pulse)
                                    begin
                                        if (requested_z >= Z_MAX_Q16 - Z_STEP_Q16)
                                            requested_z <= Z_MAX_Q16;
                                        else
                                            requested_z <= requested_z + Z_STEP_Q16;
                                    end
                                else if (zoom_in_pulse && !zoom_out_pulse)
                                    begin
                                        if (requested_z <= Z_MIN_Q16 + Z_STEP_Q16)
                                            requested_z <= Z_MIN_Q16;
                                        else
                                            requested_z <= requested_z - Z_STEP_Q16;
                                    end
                                if (toggle_axis_pulse && !(EXTENDED_CONTROLS != 0 && model_select_active == 5'd24))
                                    requested_axis_y <= !requested_axis_y;
                                // KEY2 avanca modulo 25; selecionado so e aplicado apos frame_swapped.
                                if (toggle_model_pulse)
                                    begin
                                        if (EXTENDED_CONTROLS != 0 && reverse_models)
                                            requested_model <= (requested_model == 5'd0) ? last_model : requested_model - 5'd1;
                                        else
                                            requested_model <= (requested_model == last_model) ? 5'd0 : requested_model + 5'd1;
                                    end
                            end
                        case (state)
                            ST_IDLE:
                                begin
                                    if (start_run && model_ready)
                                        begin
                                            if (use_benchmark)
                                            begin
                                                mechanical_z <= 32'sh0004_0000;
                                                camera_z_live <= 32'sh0004_0000;
                                                mechanical_speed <= 0;
                                            end
                                            theta_reg <= 10'd0;
                                            time_theta <= 10'd0;
                                            phase_q2 <= 12'd0;
                                            mechanical_phase_q2 <= 12'd0;
                                            angle_tick_counter <= 32'd0;
                                            face_reg <= 14'd0;
                                            frame_reg <= 8'd0;
                                            rotation_done <= 1'b0;
                                            state <= ST_CLEAR_PULSE;
                                        end
                                end
                            ST_CLEAR_PULSE:
                                begin
                                    // No modo continuo, rotation_done e um pulso de 1 ciclo.
                                    if (TIME_ROTATION_ENABLE == 0)
                                        rotation_done <= 1'b0;
                                    state <= (PIPELINED_SUBMIT && OVERLAP_CLEAR) ? ST_WAIT_READY : ST_WAIT_CLEAR;
                                end
                            ST_WAIT_CLEAR:
                                begin
                                    if (gpu_ready && !gpu_busy)
                                        begin
                                            state <= ST_WAIT_READY;
                                        end
                                end
                            ST_WAIT_READY:
                                begin
                                    if (gpu_ready && face_available)
                                        begin
                                            if (PIPELINED_SUBMIT != 0)
                                                begin
                                                    if (last_face) state <= ST_DRAW_WAIT;
                                                    else face_reg <= face_reg + 14'd1;
                                                end
                                            else state <= ST_DRAW_PULSE;
                                        end
                                end
                            ST_DRAW_PULSE:
                                begin
                                    if (gpu_ready && face_available)
                                        begin
                                            state <= ST_DRAW_WAIT;
                                        end
                                    else
                                        begin
                                            state <= ST_WAIT_READY;
                                        end
                                end
                            ST_DRAW_WAIT:
                                begin
                                    if (PIPELINED_SUBMIT != 0)
                                        begin
                                            // Last accepted face is retained until the ordered pipeline is empty.
                                            if (!gpu_busy) state <= ST_FRAME_DONE;
                                        end
                                    else if (gpu_done)
                                        begin
                                            if (((USE_CATALOG != 0) &&
                                                 (face_reg + 14'd1 == catalog_face_count)) ||
                                                ((USE_CATALOG == 0) &&
                                                 (face_reg == (model_select_active == 3'd0 ? 10'd5 :
                                                                model_select_active == 3'd1 ? 10'd55 :
                                                                model_select_active == 3'd2 ? 10'd91 :
                                                                model_select_active == 3'd3 ? 10'd259 : 10'd959))))
                                                begin
                                                    state <= ST_FRAME_DONE;
                                                end
                                            else
                                                begin
                                                    face_reg <= face_reg + 14'd1;
                                                    state <= ST_WAIT_READY;
                                                end
                                        end
                                end
                            ST_FRAME_DONE:
                                begin
                                    if (WAIT_FOR_SWAP == 0 || frame_swapped)
                                    begin
                                    // Amostra a fase atual somente depois do swap,
                                    // sem alterar o angulo no meio de um triangulo/quadro.
                                    if (TIME_ROTATION_ENABLE != 0)
                                        begin
                                            if (EXTENDED_CONTROLS != 0)
                                                theta_reg <= active_phase[11:2];
                                            else
                                                theta_reg <= time_theta;
                                        end
                                    // Swap confirmado: nenhum triangulo anterior utiliza
                                    // camera/eixo novos. O novo quadro comeca no CLEAR.
                                    if (LIVE_CONTROLS != 0)
                                        begin
                                            if (EXTENDED_CONTROLS != 0 && model_change && next_mechanical)
                                                begin
                                                    mechanical_z <= use_benchmark ? 32'sh0004_0000 : mechanical_default_z(requested_model);
                                                    camera_z_live <= use_benchmark ? 32'sh0004_0000 : mechanical_default_z(requested_model);
                                                    mechanical_speed <= 32'd0;
                                                    mechanical_phase_q2 <= 12'd0;
                                                    theta_reg <= 10'd0;
                                                    angle_tick_counter <= 0;
                                                end
                                            else if (mechanical && !model_change)
                                                camera_z_live <= mechanical_z;
                                            else
                                                begin
                                                    camera_z_live <= requested_z;
                                                    if (EXTENDED_CONTROLS != 0 && TIME_ROTATION_ENABLE != 0 && model_change)
                                                        theta_reg <= (requested_model == 5'd24) ? 10'd0 : phase_q2[11:2];
                                                end
                                            rotate_y_live <= requested_axis_y;
                                            model_select_active <= requested_model;
                                        end
                                    if (frame_reg == FRAME_COUNT - 1)
                                        begin
                                            if (TIME_ROTATION_ENABLE == 0)
                                                rotation_done <= 1'b1;
                                            if (AUTO_REPEAT != 0)
                                                begin
                                                    // Novo giro: primeira imagem em theta=0.
                                                    // A limpeza e refeita antes dos seis triangulos.
                                                    frame_reg <= 8'd0;
                                                    if (TIME_ROTATION_ENABLE == 0)
                                                        theta_reg <= 10'd0;
                                                    face_reg <= 14'd0;
                                                    state <= (USE_CATALOG != 0 &&
                                                              requested_model != model_select_active) ?
                                                              ST_WAIT_MODEL : ST_CLEAR_PULSE;
                                                end
                                            else
                                                begin
                                                    state <= ST_FINISHED;
                                                end
                                        end
                                    else
                                        begin
                                            frame_reg <= frame_reg + 8'd1;
                                            if (TIME_ROTATION_ENABLE == 0)
                                                theta_reg <= theta_reg + THETA_STEP;
                                            face_reg <= 14'd0;
                                            state <= (USE_CATALOG != 0 &&
                                                      requested_model != model_select_active) ?
                                                      ST_WAIT_MODEL : ST_CLEAR_PULSE;
                                        end
                                end
                                    end
                            ST_WAIT_MODEL:
                                begin
                                    if (model_ready)
                                        state <= ST_CLEAR_PULSE;
                                end
                            ST_FINISHED:
                                begin
                                    if (start_run)
                                        begin
                                            state <= ST_IDLE;
                                        end
                                end
                            default:
                                begin
                                    state <= ST_IDLE;
                                end
                        endcase
                    end
            end

endmodule
