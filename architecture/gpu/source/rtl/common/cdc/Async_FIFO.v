`timescale 1ns/1ps
// FIFO dual-clock, show-ahead, backpressure por valid/ready.
// Na FPGA usa DCFIFO Intel com ponteiros Gray e sincronizacao propria.
// No ModelSim sem FPGA_HARDWARE ha modelo funcional de FIFO Gray.
// DEPTH=2**AW. Assertion assincrona de aclr; release seguro por dominio.
// wr_ready e rd_valid permanecem baixos ate reset liberar em cada clock.
module Async_FIFO
#(
    parameter integer WIDTH = 32,
    parameter integer AW = 10
)(
    input wr_clk, input rd_clk, input rst_n,
    input wr_valid, output wr_ready, input [WIDTH-1:0] wr_data,
    output rd_valid, input rd_ready, output [WIDTH-1:0] rd_data
);
    // Dois sincronizadores de liberacao (uma cadeia em cada dominio).
    // Nao cruzar rst_mem/rst_gpu combinatorialmente no caminho ready/valid.
    (* preserve *) reg [3:0] wr_release;
    (* preserve *) reg [3:0] rd_release;
    always @(posedge wr_clk or negedge rst_n)
    begin
        if (!rst_n)
            wr_release <= 4'b0000;
        else
            wr_release <= {wr_release[2:0], 1'b1};
    end
    always @(posedge rd_clk or negedge rst_n)
    begin
        if (!rst_n)
            rd_release <= 4'b0000;
        else
            rd_release <= {rd_release[2:0], 1'b1};
    end
    wire wr_enabled = wr_release[3];
    wire rd_enabled = rd_release[3];
`ifdef FPGA_HARDWARE
    wire full, empty;
    dcfifo u_fifo
    (
        .aclr(!rst_n), .wrclk(wr_clk), .rdclk(rd_clk),
        .data(wr_data), .wrreq(wr_valid && wr_ready),
        .rdreq(rd_ready && rd_valid), .q(rd_data),
        .wrfull(full), .rdempty(empty)
    );
    assign wr_ready = !full && wr_enabled;
    assign rd_valid = !empty && rd_enabled;
    defparam
        u_fifo.lpm_type = "dcfifo",
        u_fifo.intended_device_family = "Cyclone IV GX",
        u_fifo.lpm_width = WIDTH,
        u_fifo.lpm_numwords = (1 << AW),
        u_fifo.lpm_widthu = AW,
        u_fifo.use_eab = "ON",
        u_fifo.lpm_showahead = "ON",
        u_fifo.add_ram_output_register = "OFF",
        u_fifo.overflow_checking = "ON",
        u_fifo.underflow_checking = "ON",
        u_fifo.rdsync_delaypipe = 4,
        u_fifo.wrsync_delaypipe = 4,
        u_fifo.write_aclr_synch = "ON",
        u_fifo.read_aclr_synch = "ON";
`else
    reg [WIDTH-1:0] mem [0:(1<<AW)-1];
    reg [AW:0] wp_bin, rp_bin, wp_gray, rp_gray;
    reg [AW:0] rgray_sync1,rgray_sync2,wgray_sync1,wgray_sync2;
    wire [AW:0] wp_bin_next = wp_bin + {{AW{1'b0}},1'b1};
    wire [AW:0] rp_bin_next = rp_bin + {{AW{1'b0}},1'b1};
    wire [AW:0] wp_gray_next = wp_bin_next ^ (wp_bin_next >> 1);
    wire [AW:0] rp_gray_next = rp_bin_next ^ (rp_bin_next >> 1);
    wire full = (wp_gray_next == {~rgray_sync2[AW:AW-1],rgray_sync2[AW-2:0]});
    wire empty = (rp_gray == wgray_sync2);
    assign wr_ready = wr_enabled && !full;
    assign rd_valid = rd_enabled && !empty;
    assign rd_data = mem[rp_bin[AW-1:0]];
    always @(posedge wr_clk or negedge rst_n)
    begin
        if(!rst_n)
        begin
            wp_bin <= 0;
            wp_gray <= 0;
            rgray_sync1 <= 0;
            rgray_sync2 <= 0;
        end
        else
        begin
            rgray_sync1 <= rp_gray;
            rgray_sync2 <= rgray_sync1;
            if(wr_valid && wr_ready)
            begin
                mem[wp_bin[AW-1:0]] <= wr_data;
                wp_bin <= wp_bin_next;
                wp_gray <= wp_gray_next;
            end
        end
    end
    always @(posedge rd_clk or negedge rst_n)
    begin
        if(!rst_n)
        begin
            rp_bin <= 0;
            rp_gray <= 0;
            wgray_sync1 <= 0;
            wgray_sync2 <= 0;
        end
        else
        begin
            wgray_sync1 <= wp_gray;
            wgray_sync2 <= wgray_sync1;
            if(rd_ready && rd_valid)
            begin
                rp_bin <= rp_bin_next;
                rp_gray <= rp_gray_next;
            end
        end
    end
`endif
endmodule
