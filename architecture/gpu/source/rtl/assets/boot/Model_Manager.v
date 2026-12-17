`timescale 1ns/1ps
// Detem cache_ready ate o DMA completar a transferencia do modelo ativo.
// O Scene_Controller espera esse sinal antes de iniciar o novo framebuffer.
module Model_Manager
(
    input clk,
    input rst_n,
    input boot_done_sync,
    input boot_fault_sync,
    input [4:0] selected_model,
    output dma_start,
    output [4:0] dma_model,
    input dma_done,
    input dma_fault,
    output model_ready,
    output reg load_busy,
    output reg fault
);
    localparam ST_WAIT_BOOT = 2'd0, ST_START = 2'd1, ST_LOADING = 2'd2, ST_READY = 2'd3;
    reg [1:0] state;
    reg [4:0] pending_model, loaded_model;
    reg cache_valid;
    assign dma_start = (state == ST_START);
    assign dma_model = pending_model;
    assign model_ready = boot_done_sync && cache_valid && !fault &&
                         (loaded_model == selected_model) && (state == ST_READY);
    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            state <= ST_WAIT_BOOT;
            pending_model <= 5'd0;
            loaded_model <= 5'd0;
            cache_valid <= 1'b0;
            load_busy <= 1'b0;
            fault <= 1'b0;
        end
        else
        begin
            if (boot_fault_sync || dma_fault)
            begin
                fault <= 1'b1;
                cache_valid <= 1'b0;
                load_busy <= 1'b0;
            end
            else if (!fault)
            begin
                case (state)
                    ST_WAIT_BOOT:
                    begin
                        if (boot_done_sync)
                        begin
                            pending_model <= selected_model;
                            cache_valid <= 1'b0;
                            state <= ST_START;
                        end
                    end
                    ST_START:
                    begin
                        load_busy <= 1'b1;
                        state <= ST_LOADING;
                    end
                    ST_LOADING:
                    begin
                        if (dma_done)
                        begin
                            loaded_model <= pending_model;
                            cache_valid <= 1'b1;
                            load_busy <= 1'b0;
                            state <= ST_READY;
                        end
                    end
                    ST_READY:
                    begin
                        if (selected_model != loaded_model)
                        begin
                            cache_valid <= 1'b0;
                            pending_model <= selected_model;
                            state <= ST_START;
                        end
                    end
                    default: state <= ST_WAIT_BOOT;
                endcase
            end
        end
    end
endmodule
