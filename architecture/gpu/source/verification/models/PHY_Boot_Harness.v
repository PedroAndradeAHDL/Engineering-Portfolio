`timescale 1ns/1ps
// Boot real via pinos compartilhados + teste autonomo. Roda imagem completa
// por padrao no TB full; imagem sintética de 128 palavras para teste rapido.
module PHY_Boot_Harness
#(parameter integer FULL=0)
(output reg passed=0);
    localparam integer N=FULL?768282:128;
    reg clk=0,mclk=0,rst=0;
    reg slow_clk=0;
    always #10.000 slow_clk=~slow_clk;
    always #4.545 clk=~clk;
    initial begin #8.409; forever #4.545 mclk=~mclk; end
    reg rxclk=0;
    initial begin #7.5; forever #4.545 rxclk=~rxclk; end
    wire boot_done,fault;
    wire [3:0] code,phase;
    wire [19:0] words,err_addr;
    wire [31:0] passes,tx,exp_data,act_data;
    wire [26:1] a;
    wire [31:0] dq;
    wire [3:0] be;
    wire [1:0] ce;
    wire oe,we,adsc,adsp,adv,gw,fce,foe,fwe,frst,fwp;
    reg [31:0] rom[0:N-1];
    reg [31:0] checksum;
    integer i,idx;
    reg [15:0] flash_value;
    Memory_PHY_Test_Core #(.MEM_CLOCK_MHZ(110),.TEST_WORDS(512)) dut
    (
        .clk(clk),.rst_n(rst),.slow_clk(slow_clk),.slow_rst_n(rst),.rx_clk(rxclk),.boot_done(boot_done),.fault(fault),.boot_fault_code(code),
        .words_copied(words),.passes(passes),.transactions(tx),.phase(phase),.fault_addr(err_addr),
        .expected(exp_data),.actual(act_data),.FS_ADDR(a),.FS_DQ(dq),.SSRAM_BE(be),
        .SSRAM0_CE_N(ce[0]),.SSRAM1_CE_N(ce[1]),.SSRAM_OE_N(oe),.SSRAM_WE_N(we),
        .SSRAM_ADSC_N(adsc),.SSRAM_ADSP_N(adsp),.SSRAM_ADV_N(adv),.SSRAM_GW_N(gw),
        .FL_CE_N(fce),.FL_OE_N(foe),.FL_WE_N(fwe),.FL_RST_N(frst),.FL_WP_N(fwp)
    );
    SSRAM_ISSI_Model #(.ALLOW_BURST(1)) ram(.clk(mclk),.addr(a[20:2]),.dq(dq),.ce_n(ce),
        .oe_n(oe),.we_n(we),.adsc_n(adsc),.adsp_n(adsp),.adv_n(adv),.gw_n(gw),.be_n(be));
    always @(*)
        begin
            idx=(a[22:1]-22'h080000)>>1;
            flash_value=16'hxxxx;
            if(idx>=0 && idx<N)
                flash_value=a[1] ? rom[idx][31:16] : rom[idx][15:0];
        end
    // NOR hipotetica de 150 ns e release de 35 ns, nao modelo exato U40.
    assign #(150,150,35) dq[15:0] = (!fce && !foe && frst) ? flash_value : 16'bz;
    always @(posedge clk)
        if(rst)
            begin
                if(fault) $fatal(1,"FAIL_PHY boot=%b code=%h phase=%h addr=%h expected=%h actual=%h",boot_done,code,phase,err_addr,exp_data,act_data);
                if(!boot_done && !adv) $fatal(1,"FAIL_V550 boot used burst");
                if(!fwe || fwp) $fatal(1,"FAIL_PHY flash write/protection");
                if(!fce && ce!=2'b11) $fatal(1,"FAIL_PHY bus selection overlap");
            end
    initial
        begin
            if(FULL) $readmemh("verification/data/GPU_ASSETS_SSRAM_WORDS.hex",rom);
            else
                begin
                    rom[0]=32'h41555047;rom[1]=N;rom[3]=25;checksum=0;
                    for(i=4;i<N;i=i+1) begin rom[i]=32'h7123FEBA^(i*32'h13579BDF);checksum=checksum+rom[i];end
                    rom[2]=checksum;
                end
            repeat(10) @(negedge clk); rst=1;
            wait(boot_done); @(negedge clk);
            if(words!=N) $fatal(1,"FAIL_PHY boot count %d",words);
            for(i=0;i<N;i=i+1)
                if(ram.mem[i<393216 ? 20'h20000+i : 20'hA0000+i-393216]!==rom[i])
                    $fatal(1,"FAIL_PHY boot physical contents idx=%d",i);
            wait(passes==1); @(negedge clk);
            if(tx!=8*512-3*512/4+4*64+3*32 || ram.write_advances!=3*512/4 || ram.read_advances==0) $fatal(1,"FAIL_PHY test count %d",tx);
            if(fault) $fatal(1,"FAIL_PHY final fault");
            $display("METRIC_PHY full=%d boot_words=%d tests=%d physical_wr=%d physical_rd=%d",FULL,N,tx,ram.write_commands,ram.read_commands);
            passed=1;
        end
    initial begin #2000000000; $fatal(1,"FAIL_PHY watchdog"); end
endmodule
