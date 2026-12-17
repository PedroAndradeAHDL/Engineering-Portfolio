`timescale 1ns/1ps
// Modelo FUNCIONAL de acessos isolados e burst4 opcional. ADSP/GW inativos.
// CE amostrado somente em ADSC low, como tabela ISSI; suspend mantem selecao.
// A escrita ADSC usa dado do comando; suspend write repete a mesma palavra.
// Leitura pipeline disponibiliza Q depois da segunda borda de memoria.
// Atrasos de saida nominais pessimistas -200: 3,1ns, High-Z 3,0ns.
// Nao substitui modelo do fabricante nem verifica eletricamente PCB/hold.
module SSRAM_ISSI_Model
#(parameter integer INIT_ASSETS=0, parameter integer ALLOW_BURST=0, parameter integer INTERLEAVED=0)
(
    input clk, input [18:0] addr, inout [31:0] dq,
    input [1:0] ce_n, input oe_n,we_n,adsc_n,adsp_n,adv_n,gw_n,
    input [3:0] be_n
);
    reg [31:0] mem[0:1048575];
    reg [31:0] image[0:768281];
    reg [1:0] selected=0, last_read=0, q_valid=0;
    reg [18:0] held_addr[0:1];
    reg [1:0] base_low[0:1], offset[0:1];
    reg [18:0] next_addr;
    reg [1:0] next_offset;
    integer read_advances=0, write_advances=0;
    reg [31:0] q[0:1];
    integer i,b,j;
    integer read_commands=0,write_commands=0,write_edges=0,deselect_commands=0;
    assign #(3.1,3.1,3.0) dq = (q_valid[0] && !oe_n) ? q[0] : 32'bz;
    assign #(3.1,3.1,3.0) dq = (q_valid[1] && !oe_n) ? q[1] : 32'bz;
    initial
        if (INIT_ASSETS)
            begin
                $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",image);
                for(i=0;i<768282;i=i+1)
                    if(i<393216) mem[20'h20000+i]=image[i];
                    else mem[20'hA0000+i-393216]=image[i];
            end
    always @(posedge clk)
        begin
            if (adsp_n===1'b0 || (!ALLOW_BURST && adv_n===1'b0) || gw_n===1'b0)
                $fatal(1,"FAIL_MODEL unexpected ADSP/ADV/GW");
            if (ce_n===2'b00) $fatal(1,"FAIL_MODEL both chip selects active");
            if (!adsc_n && ce_n==2'b11) deselect_commands=deselect_commands+1;
            if (!adsc_n && ce_n!=2'b11)
                begin
                    if (!we_n) write_commands=write_commands+1;
                    else read_commands=read_commands+1;
                end
            for (b=0;b<2;b=b+1)
                begin
                    // Pipeline output from previous edge; previous read remains
                    // active in suspend. Deselect is not inferred from CE alone.
                    q_valid[b] <= last_read[b];
                    if (last_read[b]) q[b] <= mem[b*524288+held_addr[b]];
                    if (!adsc_n)
                        begin
                            selected[b] <= !ce_n[b];
                            last_read[b] <= !ce_n[b] && (we_n || (&be_n));
                            if (!ce_n[b])
                                begin
                                    held_addr[b] <= addr;
                                    base_low[b]<=addr[1:0]; offset[b]<=0;
                                    if (!we_n)
                                        begin
                                            if (!oe_n || (^dq===1'bx)) $fatal(1,"FAIL_MODEL invalid write data at ADSC");
                                            for(j=0;j<4;j=j+1) if(!be_n[j]) mem[b*524288+addr][j*8+:8] <= dq[j*8+:8];
                                            write_edges=write_edges+1;
                                        end
                                end
                        end
                    else if (selected[b])
                        begin
                            last_read[b] <= we_n || (&be_n);
                            next_addr=held_addr[b];
                            if(!adv_n)
                                begin
                                    if(ce_n[b] || ce_n[1-b]==0 || offset[b]==3)
                                        $fatal(1,"FAIL_MODEL unexpected advance bank/length");
                                    next_offset=offset[b]+2'd1;
                                    next_addr[1:0]=INTERLEAVED ? (base_low[b]^next_offset) : (base_low[b]+next_offset);
                                    offset[b]<=next_offset;
                                    held_addr[b]<=next_addr;
                                    if(we_n) read_advances=read_advances+1;
                                    else write_advances=write_advances+1;
                                end
                            if (!we_n)
                                begin
                                    if (!oe_n || (^dq===1'bx)) $fatal(1,"FAIL_MODEL invalid suspend write");
                                    for(j=0;j<4;j=j+1) if(!be_n[j]) mem[b*524288+next_addr][j*8+:8] <= dq[j*8+:8];
                                    write_edges=write_edges+1;
                                end
                        end
                    else last_read[b]<=0;
                end
            if (!adv_n && (selected==0 || !adsc_n)) $fatal(1,"FAIL_MODEL ADV without selected burst");
            if (q_valid==2'b11 && !oe_n) $fatal(1,"FAIL_MODEL output contention");
        end
endmodule
