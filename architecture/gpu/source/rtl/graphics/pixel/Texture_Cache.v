`timescale 1ns/1ps
// Active texture 4096 x 32. One true-dual-port replica per pair of lanes.
// During LOAD port A writes; during DRAW both ports read independently.
// LOAD and DRAW are mutually exclusive. Read enables hold the last output
// during pipeline stalls. No additional output register / latency.
`ifdef FPGA_HARDWARE
    `define GPU_TEXTURE_TDP_IP
`elsif GPU_TEXTURE_TDP_SIM
    `define GPU_TEXTURE_TDP_IP
`endif
module Texture_Cache #(parameter integer LANES=4)
(
    input clk,
    input [LANES-1:0] rd_en,
    input [14*LANES-1:0] rd_addr,
    output [8*LANES-1:0] rd_data,
    input wr_en,
    input [11:0] wr_addr,
    input [31:0] wr_data
);
    genvar pair,half;
    generate
        for(pair=0;pair<LANES/2;pair=pair+1)
        begin : Gen_Replica
            wire read_en_a = rd_en[2*pair] && !wr_en;
            wire read_en_b = rd_en[2*pair+1] && !wr_en;
            wire [11:0] addr_a = wr_en ? wr_addr : rd_addr[14*(2*pair)+2+:12];
            wire [11:0] addr_b = rd_addr[14*(2*pair+1)+2+:12];
            wire [31:0] read_a,read_b;
            reg [1:0] byte_a,byte_b;
`ifdef GPU_TEXTURE_TDP_IP
            // 16-bit physical port width is supported by Cyclone IV M9K TDP.
            // Each 4096x16 half is estimated to use eight M9Ks (512x16).
            // Explicit primitive prevents Quartus from duplicating the RAM
            // into one Simple Dual Port memory per read lane.
            for(half=0;half<2;half=half+1)
            begin : Gen_Half
                altsyncram u_tdp
                (
                    .clock0(clk),
                    .address_a(addr_a),.address_b(addr_b),
                    .data_a(wr_data[16*half+:16]),.data_b(16'd0),
                    .wren_a(wr_en),.wren_b(1'b0),
                    .rden_a(read_en_a),.rden_b(read_en_b),
                    .byteena_a(1'b1),.byteena_b(1'b1),
                    .q_a(read_a[16*half+:16]),.q_b(read_b[16*half+:16]),
                    .aclr0(1'b0),.aclr1(1'b0),
                    .clocken0(1'b1),.clocken1(1'b1),
                    .clocken2(1'b1),.clocken3(1'b1)
                );
                defparam
                    u_tdp.lpm_type = "altsyncram",
                    u_tdp.intended_device_family = "Cyclone IV GX",
                    u_tdp.operation_mode = "BIDIR_DUAL_PORT",
                    u_tdp.ram_block_type = "M9K",
                    u_tdp.width_a = 16,
                    u_tdp.widthad_a = 12,
                    u_tdp.numwords_a = 4096,
                    u_tdp.width_b = 16,
                    u_tdp.widthad_b = 12,
                    u_tdp.numwords_b = 4096,
                    u_tdp.width_byteena_a = 1,
                    u_tdp.width_byteena_b = 1,
                    u_tdp.address_reg_b = "CLOCK0",
                    u_tdp.rdcontrol_reg_b = "CLOCK0",
                    u_tdp.indata_reg_b = "CLOCK0",
                    u_tdp.wrcontrol_wraddress_reg_b = "CLOCK0",
                    u_tdp.outdata_reg_a = "UNREGISTERED",
                    u_tdp.outdata_reg_b = "UNREGISTERED",
                    u_tdp.read_during_write_mode_mixed_ports = "DONT_CARE",
                    u_tdp.power_up_uninitialized = "TRUE";
            end
`else
            // Portable functional model of legal LOAD/DRAW traffic.
            reg [31:0] mem [0:4095];
            reg [31:0] q_a,q_b;
            assign read_a=q_a;
            assign read_b=q_b;
            always @(posedge clk)
            begin
                if(wr_en)
                    mem[addr_a]<=wr_data;
                else if(read_en_a)
                    q_a<=mem[addr_a];
                if(read_en_b)
                    q_b<=mem[addr_b];
            end
`endif
            always @(posedge clk)
            begin
                if(read_en_a)
                    byte_a<=rd_addr[14*(2*pair)+:2];
                if(read_en_b)
                    byte_b<=rd_addr[14*(2*pair+1)+:2];
            end
            assign rd_data[8*(2*pair)+:8]=read_a[8*byte_a+:8];
            assign rd_data[8*(2*pair+1)+:8]=read_b[8*byte_b+:8];
        end
    endgenerate
endmodule
`ifdef GPU_TEXTURE_TDP_IP
    `undef GPU_TEXTURE_TDP_IP
`endif
