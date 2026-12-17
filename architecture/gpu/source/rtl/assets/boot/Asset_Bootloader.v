`timescale 1ns/1ps
// Flash x16 -> palavras x32 -> SSRAM U35+U46 via Asset_Address_Map.
// Layout [magic, total_words, sum32(words[4..]), model_count=21, descriptors, payload].
// Copia e valida o SOMATORIO inteiro antes de permitir renderizacao.
module Asset_Bootloader
#(
    parameter integer ENABLE_BENCHMARK = 0,
    parameter [21:0] FLASH_BASE_WORD = 22'h080000,
    parameter [19:0] SSRAM_BASE_WORD = 20'h20000,
    parameter [19:0] MAX_WORDS = 20'd786431,
    parameter [27:0] TIMEOUT_CYCLES = 28'd240000000
)
(
    input clk,
    input rst_n,
    input benchmark_mode, input boot_mode_valid,
    output flash_req_valid,
    input flash_req_ready,
    output [21:0] flash_req_addr,
    input flash_rsp_valid,
    input [15:0] flash_rsp_data,
    output boot_req_valid,
    output boot_req_write,
    input boot_req_ready,
    output [19:0] boot_req_addr,
    output [31:0] boot_req_wdata,
    input boot_rsp_valid,
    input [31:0] boot_rsp_rdata,
    output reg boot_done,
    output reg boot_fault,
    output reg [3:0] fault_code,
    output reg [19:0] words_copied,
    output [31:0] flash_header_observed,
    // Diagnostico congelado no primeiro readback errado (fault_code=6).
    output reg [31:0] fault_expected_data,
    output reg [31:0] fault_actual_data,
    output reg [19:0] fault_word_index,
    output reg [19:0] fault_ssram_addr
);
    localparam ST_FLASH_LO_REQ = 4'd0,
               ST_FLASH_LO_WAIT = 4'd1,
               ST_FLASH_HI_REQ = 4'd2,
               ST_FLASH_HI_WAIT = 4'd3,
               ST_SRAM_REQ = 4'd4,
               ST_SRAM_WAIT = 4'd5,
               ST_FINISH = 4'd6,
               ST_ERROR = 4'd7,
               ST_VERIFY_REQ = 4'd8,
               ST_VERIFY_WAIT = 4'd9, ST_SELECT = 4'd10;
    reg [3:0] state;
    reg [15:0] half_lo;
    reg [31:0] word_reg;
    reg [19:0] total_words;
    reg [31:0] expected_checksum;
    reg [31:0] running_checksum;
    reg [27:0] watchdog;
    wire [31:0] sum_next = running_checksum + ((words_copied >= 20'd4) ? word_reg : 32'd0);
    assign flash_req_valid = (state == ST_FLASH_LO_REQ || state == ST_FLASH_HI_REQ);
    wire use_benchmark = (ENABLE_BENCHMARK != 0) && benchmark_mode;
    wire [21:0] selected_flash_base = use_benchmark ? 22'h200000 : FLASH_BASE_WORD;
    wire [31:0] selected_model_count = use_benchmark ? 32'd10 : 32'd25;
    wire [31:0] minimum_words = use_benchmark ? 32'd44 : 32'd104;
    assign flash_req_addr = selected_flash_base + {words_copied, 1'b0} +
                            (state == ST_FLASH_HI_REQ ? 22'd1 : 22'd0);
    assign boot_req_valid = (state == ST_SRAM_REQ || state == ST_VERIFY_REQ);
    assign boot_req_write = (state == ST_SRAM_REQ);
    wire [19:0] mapped_address;
    wire address_valid;
    Asset_Address_Map u_asset_map
    (
        .logical_word(words_copied),
        .physical_word(mapped_address),.valid(address_valid)
    );
    assign boot_req_addr = mapped_address;
    assign boot_req_wdata = word_reg;
    // Se a primeira palavra for rejeitada, ela permanece aqui ate o reset.
    assign flash_header_observed = word_reg;

    always @(posedge clk or negedge rst_n)
    begin
        if (!rst_n)
        begin
            state <= (ENABLE_BENCHMARK != 0) ? ST_SELECT : ST_FLASH_LO_REQ;
            half_lo <= 16'd0;
            word_reg <= 32'd0;
            total_words <= 20'd0;
            expected_checksum <= 32'd0;
            running_checksum <= 32'd0;
            watchdog <= 28'd0;
            words_copied <= 20'd0;
            boot_done <= 1'b0;
            boot_fault <= 1'b0;
            fault_code <= 4'd0;
            fault_expected_data <= 32'd0;
            fault_actual_data <= 32'd0;
            fault_word_index <= 20'd0;
            fault_ssram_addr <= 20'd0;
        end
        else
        begin
            if (!boot_done && !boot_fault)
            begin
                watchdog <= watchdog + 1'b1;
                if (watchdog >= TIMEOUT_CYCLES)
                begin
                    boot_fault <= 1'b1;
                    fault_code <= 4'd1;
                    state <= ST_ERROR;
                end
                else
                begin
                    case (state)
                        ST_SELECT:
                        begin
                            if (boot_mode_valid) state <= ST_FLASH_LO_REQ;
                        end
                        ST_FLASH_LO_REQ:
                        begin
                            if (flash_req_ready)
                                state <= ST_FLASH_LO_WAIT;
                        end
                        ST_FLASH_LO_WAIT:
                        begin
                            if (flash_rsp_valid)
                            begin
                                half_lo <= flash_rsp_data;
                                state <= ST_FLASH_HI_REQ;
                            end
                        end
                        ST_FLASH_HI_REQ:
                        begin
                            if (flash_req_ready)
                                state <= ST_FLASH_HI_WAIT;
                        end
                        ST_FLASH_HI_WAIT:
                        begin
                            if (flash_rsp_valid)
                            begin
                                word_reg <= {flash_rsp_data,half_lo};
                                state <= ST_SRAM_REQ;
                            end
                        end
                        ST_SRAM_REQ:
                        begin
                            if (boot_req_ready)
                                state <= ST_SRAM_WAIT;
                        end
                        ST_SRAM_WAIT:
                        begin
                            if (boot_rsp_valid)
                                state <= ST_VERIFY_REQ;
                        end
                        ST_VERIFY_REQ:
                        begin
                            if (boot_req_ready)
                                state <= ST_VERIFY_WAIT;
                        end
                        ST_VERIFY_WAIT:
                        begin
                            if (boot_rsp_valid)
                            begin
                                if (boot_rsp_rdata !== word_reg)
                                begin
                                    fault_code <= 4'd6;
                                    fault_expected_data <= word_reg;
                                    fault_actual_data <= boot_rsp_rdata;
                                    fault_word_index <= words_copied;
                                    fault_ssram_addr <= boot_req_addr;
                                    boot_fault <= 1'b1;
                                    state <= ST_ERROR;
                                end
                                else if (words_copied == 20'd0 && word_reg != 32'h41555047)
                                begin
                                    fault_code <= 4'd2;
                                    boot_fault <= 1'b1;
                                    state <= ST_ERROR;
                                end
                                else if (words_copied == 20'd1 &&
                                         (word_reg < minimum_words || word_reg > {12'd0,MAX_WORDS}))
                                begin
                                    fault_code <= 4'd3;
                                    boot_fault <= 1'b1;
                                    state <= ST_ERROR;
                                end
                                else if (words_copied == 20'd3 && word_reg != selected_model_count)
                                begin
                                    fault_code <= 4'd4;
                                    boot_fault <= 1'b1;
                                    state <= ST_ERROR;
                                end
                                else
                                begin
                                    if (words_copied == 20'd1)
                                        total_words <= word_reg[19:0];
                                    if (words_copied == 20'd2)
                                        expected_checksum <= word_reg;
                                    if (words_copied >= 20'd4)
                                        running_checksum <= sum_next;
                                    words_copied <= words_copied + 1'b1;
                                    if (words_copied + 1'b1 == total_words && total_words != 0)
                                    begin
                                        if (sum_next == expected_checksum)
                                        begin
                                            boot_done <= 1'b1;
                                            state <= ST_FINISH;
                                        end
                                        else
                                        begin
                                            fault_code <= 4'd5;
                                            boot_fault <= 1'b1;
                                            state <= ST_ERROR;
                                        end
                                    end
                                    else
                                        state <= ST_FLASH_LO_REQ;
                                end
                            end
                        end
                        default: state <= ST_ERROR;
                    endcase
                end
            end
        end
    end
endmodule
