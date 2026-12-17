`timescale 1ns/1ps
// V5.4.0: single access, split request sequencer / registered physical I/O.
// V5.5.0: one logical request outstanding, optional aligned burst4, two read lines.
// EXTERNAL_PHY=1: board PHY AFTER Flash mux. =0: local PHY for legacy modules/TBs.
// c4 posedge timeline: C0 accept; C1 ADSC command; C2 data/hold;
// WRITE C3 deselect + ack. READ externo C3/C4 hold, C5 deselect + ack.
// Local legado preserva leitura C4. RX externo passa por FF de retiming.
// CE high + ADSC low explicitly deselects both chips (ISSI truth table).
module SSRAM_Controller
#(parameter integer EXTERNAL_PHY=0, parameter integer ENABLE_BURST=0, parameter integer NATIVE_BURST=0)
(
    input clk, input rst,
    input req_native, input [107:0] req_extra,
    input req_valid, output req_ready,
    input req_write, input req_burst, input [19:0] req_addr,
    input [31:0] req_wdata, input [3:0] req_byte_en,
    output reg rsp_valid, output reg [31:0] rsp_rdata,
    output ssram_clk, output [18:0] ssram_addr,
    inout [31:0] ssram_dq,
    output [1:0] ssram_ce_n,
    output ssram_oe_n, ssram_we_n, ssram_adsc_n, ssram_adsp_n,
    output ssram_adv_n, ssram_gw_n,
    output [3:0] ssram_be_n,
    output flash_ce_n, flash_oe_n, flash_we_n, flash_rst_n, flash_wp_n,
    input [31:0] phy_rdata,
    output [31:0] phy_wdata,
    output phy_drive
);
    localparam ST_IDLE=4'd0, ST_COMMAND=4'd1, ST_DATA=4'd2,
               ST_READ_HOLD=4'd3, ST_COMPLETE=4'd4, ST_NOOP=4'd5, ST_RX_SETTLE=4'd6,
               ST_ADVANCE=4'd7, ST_BURST_RX=4'd8, ST_LOOKUP=4'd9, ST_BURST_REPLY=4'd10;
    reg [3:0] state;
    reg txn_burst, txn_asset;
    reg txn_native;
    reg [107:0] txn_extra;
    reg [1:0] advance_count, capture_count, requested_word;
    reg video_valid, asset_valid;
    reg [17:0] video_tag, asset_tag;
    reg [31:0] video_line [0:3];
    reg [31:0] asset_line [0:3];
    wire burst_enabled = (ENABLE_BURST != 0) && (EXTERNAL_PHY != 0);
    wire read_burst = burst_enabled && req_burst && !req_write;
    wire native_write = (NATIVE_BURST!=0) && burst_enabled && req_native && req_burst && req_write && req_addr[1:0]==0;
    wire write_burst = burst_enabled && req_burst && req_write && req_addr[1:0]==0 && (native_write || req_byte_en==4'hF);
    wire req_asset = req_addr[18:17]!=2'b00;
    
    reg txn_write;
    reg [19:0] txn_addr;
    reg [31:0] txn_wdata;
    reg [3:0] txn_byte_en;
    wire hit = txn_asset ? (asset_valid && asset_tag==txn_addr[19:2]) : (video_valid && video_tag==txn_addr[19:2]);
    wire active = (state==ST_COMMAND || state==ST_DATA || state==ST_READ_HOLD || state==ST_RX_SETTLE || state==ST_ADVANCE || state==ST_BURST_RX);
    wire [1:0] raw_ce_n = !active ? 2'b11 : txn_addr[19] ? 2'b01 : 2'b10;
    wire raw_oe_n = !active || txn_write;
    wire raw_we_n = !active || !txn_write;
    // ADSC low em COMMAND e idle/deselect. ADV low apenas nos tres clocks seguintes.
    wire raw_adsc_n = active && state!=ST_COMMAND;
    wire raw_adv_n = state!=ST_ADVANCE;
    wire [3:0] raw_be_n = active && txn_write ? ~txn_byte_en : 4'hF;
    wire [31:0] captured_data;
    assign req_ready = rst && state==ST_IDLE;
    assign ssram_clk = ~clk; // only legacy/simulation; board uses PLL c1.
    assign phy_wdata = txn_wdata;
    assign phy_drive = active && txn_write;
    assign flash_ce_n=1'b1;
    assign flash_oe_n=1'b1;
    assign flash_we_n=1'b1;
    assign flash_rst_n=1'b1;
    assign flash_wp_n=1'b0;
    generate
        if (EXTERNAL_PHY!=0)
            begin : g_external
                assign ssram_addr=txn_addr[18:0];
                assign ssram_ce_n=raw_ce_n;
                assign ssram_oe_n=raw_oe_n;
                assign ssram_we_n=raw_we_n;
                assign ssram_adsc_n=raw_adsc_n;
                assign ssram_adsp_n=1'b1;
                assign ssram_adv_n=raw_adv_n;
                assign ssram_gw_n=1'b1;
                assign ssram_be_n=raw_be_n;
                assign ssram_dq=32'bz;
                assign captured_data=phy_rdata;
            end
        else
            begin : g_local
                wire [26:1] a;
                assign ssram_addr=a[20:2];
                Shared_Memory_PHY u_local_phy
                (
                    .clk(clk),.rst_n(rst),.rx_clk(clk),.s_addr(txn_addr[18:0]),
                    .s_ce_n(raw_ce_n),.s_be_n(raw_be_n),.s_oe_n(raw_oe_n),
                    .s_we_n(raw_we_n),.s_adsc_n(raw_adsc_n),.s_adsp_n(1'b1),
                    .s_adv_n(raw_adv_n),.s_gw_n(1'b1),.s_wdata(txn_wdata),
                    .s_drive(phy_drive),.rdata(captured_data),
                    .f_addr(22'd0),.f_ce_n(1'b1),.f_oe_n(1'b1),.f_rst_n(1'b1),.overlap(),
                    .FS_ADDR(a),.FS_DQ(ssram_dq),.SSRAM_BE(ssram_be_n),
                    .SSRAM0_CE_N(ssram_ce_n[0]),.SSRAM1_CE_N(ssram_ce_n[1]),
                    .SSRAM_OE_N(ssram_oe_n),.SSRAM_WE_N(ssram_we_n),
                    .SSRAM_ADSC_N(ssram_adsc_n),.SSRAM_ADSP_N(ssram_adsp_n),
                    .SSRAM_ADV_N(ssram_adv_n),.SSRAM_GW_N(ssram_gw_n),
                    .FL_CE_N(),.FL_OE_N(),.FL_RST_N(),.FL_WE_N(),.FL_WP_N()
                );
            end
    endgenerate

    always @(posedge clk or negedge rst)
        begin
            if (!rst)
                begin
                    state <= ST_IDLE;
                    txn_native<=0; txn_extra<=0;
                    txn_burst<=0; txn_asset<=0; advance_count<=0; capture_count<=0; requested_word<=0;
                    video_valid<=0; asset_valid<=0; video_tag<=0; asset_tag<=0;
                    txn_write <= 1'b0;
                    txn_addr <= 20'd0;
                    txn_wdata <= 32'd0;
                    txn_byte_en <= 4'd0;
                    rsp_valid <= 1'b0;
                    rsp_rdata <= 32'd0;
                end
            else
                begin
                    rsp_valid <= 1'b0;
                    case (state)
                        ST_IDLE:
                            begin
                                if (req_valid && req_ready)
                                    begin
                                        txn_write <= req_write;
                                        txn_addr <= read_burst ? {req_addr[19:2],2'b00} : req_addr;
                                        txn_burst <= read_burst || write_burst;
                                        txn_native <= native_write;
                                        if(native_write) txn_extra <= req_extra;
                                        txn_asset <= req_asset;
                                        requested_word <= req_addr[1:0];
                                        advance_count<=0; capture_count<=0;
                                        txn_wdata <= req_wdata;
                                        txn_byte_en <= req_byte_en;
                                        if (req_write && req_byte_en==0 && !native_write) state <= ST_NOOP;
                                        else if (read_burst) state <= ST_LOOKUP;
                                        else state <= ST_COMMAND;
                                    end
                            end
                        ST_COMMAND:
                            begin
                                // Invalidation uses the registered physical line address.
                                if (txn_write)
                                    begin
                                        if (video_valid && video_tag==txn_addr[19:2]) video_valid<=0;
                                        if (asset_valid && asset_tag==txn_addr[19:2]) asset_valid<=0;
                                    end
                                // The PHY captures the old registered word on this edge.
                                // Prepare the next word in registers, not a mux on the IO path.
                                if (txn_native)
                                    begin
                                        {txn_wdata,txn_byte_en} <= txn_extra[35:0];
                                        txn_extra <= {36'd0,txn_extra[107:36]};
                                    end
                                state <= txn_burst ? ST_ADVANCE : ST_DATA;
                            end
                        ST_LOOKUP:
                            begin
                                // Tag compare and word selection use only registered inputs.
                                // On miss, rsp_rdata is not valid until ST_BURST_REPLY.
                                rsp_rdata <= txn_asset ? asset_line[requested_word] : video_line[requested_word];
                                if (hit)
                                    begin
                                        rsp_valid<=1;
                                        state<=ST_IDLE;
                                    end
                                else state<=ST_COMMAND;
                            end
                        // C0 = registered request (after lookup on read miss); C1 pad ADSC, C2..C4 pad ADV.
                        // At 110 MHz: memory output Q0 after C2+phase_mem,
                        // IOE capture C3+phase_rx, retime C4 falling, consume C5.
                        // Q1..Q3 consumed C6..C8. OE remains active through C8.
                        ST_ADVANCE:
                            begin
                                if (txn_native && advance_count!=2)
                                    begin
                                        {txn_wdata,txn_byte_en} <= txn_extra[35:0];
                                        txn_extra <= {36'd0,txn_extra[107:36]};
                                    end
                                if (advance_count==2)
                                    state <= txn_write ? ST_COMPLETE : ST_BURST_RX;
                                else advance_count <= advance_count+1'b1;
                            end
                        ST_BURST_RX:
                            begin
                                if (txn_asset) asset_line[capture_count]<=captured_data;
                                else video_line[capture_count]<=captured_data;
                                if (capture_count==3)
                                    begin
                                        if (txn_asset) begin asset_tag<=txn_addr[19:2]; asset_valid<=1; end
                                        else begin video_tag<=txn_addr[19:2]; video_valid<=1; end
                                        state<=ST_BURST_REPLY;
                                    end
                                else capture_count<=capture_count+1'b1;
                            end
                        // Isolate indexed cache mux from request/address arbitration.
                        ST_BURST_REPLY:
                            begin
                                rsp_rdata <= txn_asset ? asset_line[requested_word] : video_line[requested_word];
                                rsp_valid<=1;
                                state<=ST_IDLE;
                            end
                        ST_DATA: state <= txn_write ? ST_COMPLETE : ST_READ_HOLD;
                        ST_READ_HOLD: state <= EXTERNAL_PHY != 0 ? ST_RX_SETTLE : ST_COMPLETE;
                        ST_RX_SETTLE: state <= ST_COMPLETE;
                        ST_COMPLETE:
                            begin
                                if (!txn_write)
                                    rsp_rdata <= captured_data;
                                rsp_valid <= 1'b1;
                                state <= ST_IDLE;
                            end
                        ST_NOOP:
                            begin
                                rsp_valid <= 1'b1;
                                state <= ST_IDLE;
                            end
                        default: state <= ST_IDLE;
                    endcase
                end
        end
endmodule
