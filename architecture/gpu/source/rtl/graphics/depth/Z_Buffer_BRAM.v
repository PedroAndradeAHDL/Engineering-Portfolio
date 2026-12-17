`timescale 1ns/1ps
// V08: 4 lanes Z9 por palavra de 36 bits, 120000 palavras, M9K.
// Preserva protocolo valid/ready de Z_Buffer_SSRAM.
// Entrada e saida logicas de Z16; dentro do bloco a profundidade e Z9.
// Quantizacao: z16>>4 saturada em 510. 511 representa fundo (FAR).
// A comparacao no Raster_Pipeline tambem usa a mesma quantizacao.
`ifdef FPGA_HARDWARE
    `define GPU_Z9_SEGMENT_IP
`elsif GPU_TEXTURE_TDP_SIM
    `ifndef GPU_Z9_FAST_SIM
        `define GPU_Z9_SEGMENT_IP
    `endif
`endif
module Z_Buffer_BRAM
#(
    parameter integer WORDS = 120000,
    parameter integer PARALLEL_RW = 0,
    parameter integer ADDR_BITS = (WORDS > 1 ? $clog2(WORDS) : 1)
)(
    input clk, input rst,
    input clear_start, output reg clear_busy, output reg clear_done, output ready,
    input rd_req, output rd_ready, input [16:0] rd_addr,
    output reg rd_rsp_valid, output [63:0] rd_data, output reg rd_error,
    input wr_req, output wr_ready, input [16:0] wr_addr,
    input [63:0] wr_data, input [3:0] wr_mask,
    output reg wr_rsp_valid, output reg wr_error
);
    reg [16:0] clear_addr;
    wire rd_accept = rd_req && rd_ready;
    wire wr_accept = wr_req && wr_ready;
    assign ready = rst && !clear_busy && !clear_start;
    assign rd_ready = ready;
    // Mixed-port same-address collision is forbidden; independent addresses overlap.
    assign wr_ready = ready && (!rd_req || (PARALLEL_RW && rd_addr != wr_addr));

    wire [35:0] ram_q;
    wire [35:0] ram_d;
    wire [35:0] incoming_z9;
    wire [16:0] ram_wr_addr = clear_busy ? clear_addr : wr_addr;
    wire [3:0] ram_mask = clear_busy ? 4'b1111 : wr_mask;
    wire ram_wren = rst && (clear_busy || (wr_accept && wr_addr < WORDS && |wr_mask));
    wire ram_rden = rd_accept && rd_addr < WORDS;
    genvar i;
    generate
        for(i=0;i<4;i=i+1)
        begin : Gen_Z9
            wire [15:0] zin = wr_data[16*i +: 16];
            wire [8:0] code9 = zin >= 16'h1FE0 ? 9'd510 : zin[12:4];
            assign incoming_z9[i*9 +: 9] = code9;
            assign rd_data[i*16 +: 16] = {7'd0,ram_q[i*9 +: 9]};
        end
    endgenerate
    assign ram_d = clear_busy ? {4{9'h1ff}} : incoming_z9;

    // V590 FIX03: map 30000 logical groups to 30 physical slices of 1024.
    // Each slice is 1024 x 36, i.e. four native 1024 x 9 M9K blocks.
    // Tail 720 words is unreachable; all bounds/clear rules remain unchanged.
    genvar slice;
    generate
    if (WORDS == 30000)
    begin : Gen_Segmented_Z9
        localparam integer SLICES = 30;
        wire [36*SLICES-1:0] slice_q;
        reg [SLICES-1:0] read_select;
        reg [35:0] selected_q;
        integer j;
        always @(posedge clk or negedge rst)
        begin
            if (!rst)
                read_select <= {SLICES{1'b0}};
            else if (ram_rden)
                read_select <= (30'b1 << rd_addr[14:10]);
        end
        always @(*)
        begin
            selected_q = 36'd0;
            for (j=0;j<SLICES;j=j+1)
                selected_q = selected_q | (slice_q[36*j +: 36] & {36{read_select[j]}});
        end
        assign ram_q = selected_q;
        for (slice=0;slice<SLICES;slice=slice+1)
        begin : Gen_Slice
            localparam [4:0] SLICE_ID = slice;
            wire slice_wr = ram_wren && (ram_wr_addr[14:10] == SLICE_ID);
            wire slice_rd = ram_rden && (rd_addr[14:10] == SLICE_ID);
`ifdef GPU_Z9_SEGMENT_IP
            altsyncram u_z9_m9k
            (
                .clock0(clk),
                .address_a(ram_wr_addr[9:0]),.data_a(ram_d),.wren_a(slice_wr),
                .byteena_a(ram_mask),
                .address_b(rd_addr[9:0]),.rden_b(slice_rd),.q_b(slice_q[36*slice +: 36]),
                .aclr0(1'b0),.aclr1(1'b0),
                .clocken0(1'b1),.clocken1(1'b1),
                .clocken2(1'b1),.clocken3(1'b1)
            );
            defparam
                u_z9_m9k.lpm_type = "altsyncram",
                u_z9_m9k.intended_device_family = "Cyclone IV GX",
                u_z9_m9k.operation_mode = "DUAL_PORT",
                u_z9_m9k.ram_block_type = "M9K",
                u_z9_m9k.width_a = 36,
                u_z9_m9k.widthad_a = 10,
                u_z9_m9k.numwords_a = 1024,
                u_z9_m9k.width_b = 36,
                u_z9_m9k.widthad_b = 10,
                u_z9_m9k.numwords_b = 1024,
                u_z9_m9k.width_byteena_a = 4,
                u_z9_m9k.byte_size = 9,
                u_z9_m9k.address_reg_b = "CLOCK0",
                u_z9_m9k.rdcontrol_reg_b = "CLOCK0",
                u_z9_m9k.outdata_reg_b = "UNREGISTERED",
                u_z9_m9k.read_during_write_mode_mixed_ports = "DONT_CARE",
                u_z9_m9k.power_up_uninitialized = "TRUE";
`else
            reg [35:0] mem [0:1023];
            reg [35:0] q;
            integer k;
            assign slice_q[36*slice +: 36] = q;
            always @(posedge clk)
            begin
                if (slice_rd)
                    q <= mem[rd_addr[9:0]];
                if (slice_wr)
                begin
                    for (k=0;k<4;k=k+1)
                        if (ram_mask[k]) mem[ram_wr_addr[9:0]][k*9 +: 9] <= ram_d[k*9 +: 9];
                end
            end
`endif
        end
    end
    else
    begin : Gen_Legacy_Z9
`ifdef FPGA_HARDWARE
    altsyncram u_z9_m9k
    (
        .clock0(clk),
        .address_a(ram_wr_addr[ADDR_BITS-1:0]),.data_a(ram_d),.wren_a(ram_wren),
        .byteena_a(ram_mask),
        .address_b(rd_addr[ADDR_BITS-1:0]),.rden_b(ram_rden),.q_b(ram_q),
        .aclr0(1'b0),.aclr1(1'b0),
        .clocken0(1'b1),.clocken1(1'b1),
        .clocken2(1'b1),.clocken3(1'b1)
    );
    defparam
        u_z9_m9k.lpm_type = "altsyncram",
        u_z9_m9k.intended_device_family = "Cyclone IV GX",
        u_z9_m9k.operation_mode = "DUAL_PORT",
        u_z9_m9k.ram_block_type = "M9K",
        u_z9_m9k.width_a = 36,
        u_z9_m9k.widthad_a = ADDR_BITS,
        u_z9_m9k.numwords_a = WORDS,
        u_z9_m9k.width_b = 36,
        u_z9_m9k.widthad_b = ADDR_BITS,
        u_z9_m9k.numwords_b = WORDS,
        u_z9_m9k.width_byteena_a = 4,
        u_z9_m9k.byte_size = 9,
        u_z9_m9k.address_reg_b = "CLOCK0",
        u_z9_m9k.rdcontrol_reg_b = "CLOCK0",
        u_z9_m9k.outdata_reg_b = "UNREGISTERED",
        u_z9_m9k.read_during_write_mode_mixed_ports = "DONT_CARE",
        u_z9_m9k.power_up_uninitialized = "TRUE";
`else
    reg [35:0] memory [0:WORDS-1];
    reg [35:0] rd_q;
    integer k;
    assign ram_q = rd_q;
    always @(posedge clk)
    begin
        if (ram_rden)
            rd_q <= memory[rd_addr];
        if (ram_wren)
        begin
            for (k=0;k<4;k=k+1)
                if (ram_mask[k]) memory[ram_wr_addr][k*9 +: 9] <= ram_d[k*9 +: 9];
        end
    end
`endif
    end
    endgenerate
    always @(posedge clk or negedge rst)
    begin
        if (!rst)
        begin
            clear_busy <= 1'b0;
            clear_done <= 1'b0;
            clear_addr <= 17'd0;
            rd_rsp_valid <= 1'b0;
            wr_rsp_valid <= 1'b0;
            rd_error <= 1'b0;
            wr_error <= 1'b0;
        end
        else
        begin
            clear_done <= 1'b0;
            rd_rsp_valid <= rd_accept;
            wr_rsp_valid <= wr_accept;
            rd_error <= rd_accept && rd_addr >= WORDS;
            wr_error <= wr_accept && wr_addr >= WORDS;
            if (clear_busy)
            begin
                if (clear_addr == WORDS - 1)
                begin
                    clear_busy <= 1'b0;
                    clear_done <= 1'b1;
                end
                else clear_addr <= clear_addr + 17'd1;
            end
            else if (clear_start)
            begin
                clear_busy <= 1'b1;
                clear_addr <= 17'd0;
            end
        end
    end
endmodule

`ifdef GPU_Z9_SEGMENT_IP
    `undef GPU_Z9_SEGMENT_IP
`endif
