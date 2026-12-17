`timescale 1ns/1ps
// Bancada destrutiva SOMENTE na SSRAM volatil, nunca grava a Flash.
// Boot real, seguido por fill/verify em ambos os chips, walking bits e 16 masks.
// TEST_WORDS=1048576 cobre todas as palavras fisicas. Cada passe e repetido.
module Memory_PHY_Test_Core
#(parameter integer MEM_CLOCK_MHZ=100, parameter integer TEST_WORDS=1048576, parameter integer COMMON_FIFO_RESET=0, parameter integer TEST_BURST=1)
(
    input clk, input rst_n,
    input slow_clk, input slow_rst_n, input rx_clk, input fifo_reset_n,
    output boot_done, output fault,
    output [3:0] boot_fault_code,
    output [19:0] words_copied,
    output reg [31:0] passes, transactions,
    output reg [3:0] phase,
    output [19:0] fault_addr,
    output [31:0] expected, actual,
    output [26:1] FS_ADDR, inout [31:0] FS_DQ,
    output [3:0] SSRAM_BE,
    output SSRAM0_CE_N,SSRAM1_CE_N,SSRAM_OE_N,SSRAM_WE_N,
    output SSRAM_ADSC_N,SSRAM_ADSP_N,SSRAM_ADV_N,SSRAM_GW_N,
    output FL_CE_N,FL_OE_N,FL_WE_N,FL_RST_N,FL_WP_N
);
    wire f_req,f_ready,f_rsp;
    wire [21:0] f_req_addr,f_addr;
    wire [15:0] f_rsp_data;
    wire f_ce,f_oe,f_rst;
    wire b_req,b_ready,b_write,b_rsp;
    wire [19:0] b_addr;
    wire [31:0] b_wdata,b_rdata;
    wire b_fault;
    wire [19:0] b_fault_addr;
    wire [31:0] b_expected,b_actual;
    wire [31:0] rx_data,tx_data;
    wire drive,overlap;
    wire [18:0] s_addr;
    wire [1:0] s_ce;
    wire [3:0] s_be;
    wire s_oe,s_we,s_adsc,s_adsp,s_adv,s_gw;
    wire ready,rsp;
    wire [31:0] rsp_data;
    wire [31:0] dummy_dq;
    reg waiting,test_fault;
    reg [19:0] index;
    reg [19:0] error_addr;
    reg [31:0] error_expected,error_actual;
    // Alterna bancos a cada endereco, testa alias em todos os bits.
    // Phase 14 reads four words from the same physical line before switching
    // banks. Same addresses as phase 13, reordered to exercise cache hits.
    wire [19:0] addr = (TEST_BURST && TEST_WORDS%8==0 && phase==14) ?
                       {index[2],index[19:3],index[1:0]} : {index[0],index[19:1]};
    wire [19:0] test_addr = (phase<4 || phase>=11) ? addr : {((phase<8) ? index[5] : index[4]),19'h00010};
    wire [31:0] address_pattern = {12'hA5C,addr} ^ 32'h5A36C9E7;
    wire [31:0] one = 32'h1 << index[4:0];
    wire [3:0] mask = index[3:0];
    wire [31:0] mask32 = {{8{mask[3]}},{8{mask[2]}},{8{mask[1]}},{8{mask[0]}}};
    function [31:0] pseudo_pattern;
        input [19:0] address;
        reg [31:0] v;
        begin
            v={12'hD37,address};
            v=v^(v<<13);v=v^(v>>17);v=v^(v<<5);
            pseudo_pattern=v;
        end
    endfunction
    wire [31:0] checker_pattern = (index[0]^(TEST_BURST ? index[3] : index[1])) ? 32'hAAAAAAAA : 32'h55555555;
    wire [31:0] data_pattern = phase<2 ? address_pattern : phase<4 ? ~address_pattern :
                                  phase<6 ? one : phase<8 ? ~one :
                                  phase==8 ? 32'h12345678 : phase==9 ? 32'hA5C39E07 :
                                  phase==10 ? ((32'h12345678 & ~mask32) | (32'hA5C39E07 & mask32)) :
                                  phase<13 ? checker_pattern : pseudo_pattern(addr);
    wire t_write = (phase==0 || phase==2 || phase==4 || phase==6 || phase==8 || phase==9 || phase==11 || phase==13);
    wire t_req = boot_done && !fault && !waiting;
    wire t_burst = TEST_BURST && ((phase==11 && TEST_WORDS%8==0) || phase==1 || phase==3 || phase==12 || phase==14);
    wire [3:0] t_be = phase==9 ? mask : 4'hF;
    wire sf_req,sf_ready,sf_rsp;
    wire [21:0] sf_addr;
    wire [15:0] sf_data;
    wire s_ready,s_rsp;
    wire [31:0] s_rsp_data;
    wire m_req,m_write,m_burst;
    wire [19:0] m_addr;
    wire [31:0] m_wdata;
    wire [3:0] m_be;
    wire cdc_rst_n= COMMON_FIFO_RESET ? fifo_reset_n : slow_rst_n;
    Memory_Request_CDC #(.COMMON_FIFO_RESET(1),.REQ_WIDTH(22),.RSP_WIDTH(16)) u_flash_bridge
        (.slow_clk(slow_clk),.fast_clk(clk),.rst_n(slow_rst_n),.fifo_reset_n(cdc_rst_n),
         .slow_valid(sf_req),.slow_ready(sf_ready),.slow_request(sf_addr),
         .slow_rsp_valid(sf_rsp),.slow_response(sf_data),
         .fast_valid(f_req),.fast_ready(f_ready),.fast_request(f_req_addr),
         .fast_rsp_valid(f_rsp),.fast_response(f_rsp_data));
    Memory_Request_CDC #(.COMMON_FIFO_RESET(1),.REQ_WIDTH(58),.RSP_WIDTH(32)) u_test_bridge
        (.slow_clk(slow_clk),.fast_clk(clk),.rst_n(slow_rst_n),.fifo_reset_n(cdc_rst_n),
         .slow_valid(!boot_done ? b_req : t_req),.slow_ready(s_ready),
         .slow_request(!boot_done ? {1'b0,b_write,b_addr,b_wdata,4'hF} : {t_burst,t_write,test_addr,data_pattern,t_be}),
         .slow_rsp_valid(s_rsp),.slow_response(s_rsp_data),
         .fast_valid(m_req),.fast_ready(ready),.fast_request({m_burst,m_write,m_addr,m_wdata,m_be}),
         .fast_rsp_valid(rsp),.fast_response(rsp_data));
    assign b_ready = !boot_done && s_ready;
    assign b_rsp = !boot_done && s_rsp;
    assign b_rdata = s_rsp_data;
    reg overlap_sticky;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg overlap_meta;
    reg overlap_sync;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) overlap_sticky <= 0;
        else if (overlap) overlap_sticky <= 1;
    always @(posedge slow_clk or negedge slow_rst_n)
        if (!slow_rst_n) begin overlap_meta<=0; overlap_sync<=0; end
        else begin overlap_meta<=overlap_sticky; overlap_sync<=overlap_meta; end
    assign fault = b_fault || test_fault;
    assign fault_addr = b_fault ? b_fault_addr : error_addr;
    assign expected = b_fault ? b_expected : error_expected;
    assign actual = b_fault ? b_actual : error_actual;
    Flash_Controller #(.WAIT_CYCLES((MEM_CLOCK_MHZ+4)/5+4),
                       .RESET_LOW_CYCLES(3*MEM_CLOCK_MHZ),
                       .RESET_RECOVERY_CYCLES(5*MEM_CLOCK_MHZ),
                       .RELEASE_CYCLES((MEM_CLOCK_MHZ+19)/20+1)) u_flash
    (
        .clk(clk),.rst_n(rst_n),.req_valid(f_req),.req_ready(f_ready),
        .req_addr(f_req_addr),.rsp_valid(f_rsp),.rsp_data(f_rsp_data),
        .flash_dq_in(rx_data[15:0]),.flash_word_addr(f_addr),
        .flash_ce_n(f_ce),.flash_oe_n(f_oe),.flash_rst_n(f_rst),
        .flash_we_n(),.flash_wp_n()
    );
    Asset_Bootloader u_boot
    (.benchmark_mode(1'b0),.boot_mode_valid(1'b1),
        .clk(slow_clk),.rst_n(slow_rst_n),.flash_req_valid(sf_req),.flash_req_ready(sf_ready),
        .flash_req_addr(sf_addr),.flash_rsp_valid(sf_rsp),.flash_rsp_data(sf_data),
        .boot_req_valid(b_req),.boot_req_ready(b_ready),.boot_req_write(b_write),
        .boot_req_addr(b_addr),.boot_req_wdata(b_wdata),.boot_rsp_valid(b_rsp),.boot_rsp_rdata(b_rdata),
        .boot_done(boot_done),.boot_fault(b_fault),.fault_code(boot_fault_code),
        .words_copied(words_copied),.flash_header_observed(),.fault_expected_data(b_expected),
        .fault_actual_data(b_actual),.fault_word_index(),.fault_ssram_addr(b_fault_addr)
    );
    SSRAM_Controller #(.EXTERNAL_PHY(1),.ENABLE_BURST(TEST_BURST)) u_ssram_controller
    (
        .clk(clk),.rst(rst_n),.req_valid(m_req),.req_ready(ready),
        .req_write(m_write),.req_burst(m_burst),.req_addr(m_addr),
        .req_wdata(m_wdata),.req_byte_en(m_be),
        .rsp_valid(rsp),.rsp_rdata(rsp_data),.ssram_clk(),.ssram_addr(s_addr),.ssram_dq(dummy_dq),
        .ssram_ce_n(s_ce),.ssram_oe_n(s_oe),.ssram_we_n(s_we),.ssram_adsc_n(s_adsc),
        .ssram_adsp_n(s_adsp),.ssram_adv_n(s_adv),.ssram_gw_n(s_gw),.ssram_be_n(s_be),
        .flash_ce_n(),.flash_oe_n(),.flash_we_n(),.flash_rst_n(),.flash_wp_n(),
        .phy_rdata(rx_data),.phy_wdata(tx_data),.phy_drive(drive)
    );
    Shared_Memory_PHY #(.INDEPENDENT_RX(1)) u_memory_phy
    (
        .clk(clk),.rst_n(rst_n),.rx_clk(rx_clk),.s_addr(s_addr),.s_ce_n(s_ce),.s_be_n(s_be),
        .s_oe_n(s_oe),.s_we_n(s_we),.s_adsc_n(s_adsc),.s_adsp_n(s_adsp),
        .s_adv_n(s_adv),.s_gw_n(s_gw),.s_wdata(tx_data),.s_drive(drive),.rdata(rx_data),
        .f_addr(f_addr),.f_ce_n(f_ce),.f_oe_n(f_oe),.f_rst_n(f_rst),.overlap(overlap),
        .FS_ADDR(FS_ADDR),.FS_DQ(FS_DQ),.SSRAM_BE(SSRAM_BE),
        .SSRAM0_CE_N(SSRAM0_CE_N),.SSRAM1_CE_N(SSRAM1_CE_N),
        .SSRAM_OE_N(SSRAM_OE_N),.SSRAM_WE_N(SSRAM_WE_N),.SSRAM_ADSC_N(SSRAM_ADSC_N),
        .SSRAM_ADSP_N(SSRAM_ADSP_N),.SSRAM_ADV_N(SSRAM_ADV_N),.SSRAM_GW_N(SSRAM_GW_N),
        .FL_CE_N(FL_CE_N),.FL_OE_N(FL_OE_N),.FL_WE_N(FL_WE_N),.FL_RST_N(FL_RST_N),.FL_WP_N(FL_WP_N)
    );
    always @(posedge slow_clk or negedge slow_rst_n)
        begin
            if (!slow_rst_n)
                begin
                    passes<=0;transactions<=0;phase<=0;index<=0;
                    waiting<=0;test_fault<=0;error_addr<=0;error_expected<=0;error_actual<=0;
                end
            else if (!fault)
                begin
                    if (overlap_sync)
                        begin
                            test_fault<=1;error_addr<=test_addr;
                            error_expected<=32'h4F564552;error_actual<=32'h4C415021;
                        end
                    else if (boot_done)
                        begin
                            if (t_req && s_ready) waiting<=1;
                            if (waiting && s_rsp)
                                begin
                                    waiting<=0;
                                    transactions<=transactions+1'b1;
                                    if (!t_write && s_rsp_data!==data_pattern)
                                        begin
                                            test_fault<=1;error_addr<=test_addr;
                                            error_expected<=data_pattern;error_actual<=s_rsp_data;
                                        end
                                    else if (phase<4 || phase>=11)
                                        begin
                                            if (index==TEST_WORDS-1 || (phase==11 && t_burst && index==TEST_WORDS-7))
                                                begin
                                                    index<=0;
                                                    if (phase==14) begin phase<=0;passes<=passes+1'b1;end
                                                    else phase<=phase+1'b1;
                                                end
                                            else if (phase==11 && t_burst && index[0]) index<=index+20'd7;
                                            else index<=index+1'b1;
                                        end
                                    else if (phase<8)
                                        begin
                                            if (phase==4 || phase==6) phase<=phase+1'b1;
                                            else if (index==63) begin index<=0;phase<=phase+1'b1;end
                                            else begin index<=index+1'b1;phase<=phase-1'b1;end
                                        end
                                    else if (phase==8 || phase==9) phase<=phase+1'b1;
                                    else if (index==31)
                                        begin index<=0;phase<=11;end
                                    else begin index<=index+1'b1;phase<=8;end
                                end
                        end
                end
        end
endmodule
