`timescale 1ns/1ps
// Cobertura exaustiva dos 570400 enderecos logicos da imagem GPUA V530.
// Verifica isolamento das areas 0x00000..0x1FFFF e 0x80000..0x9FFFF
// utilizadas pelos dois framebuffers. Esta bancada NAO modela timing SSRAM.
module Asset_Address_Map_TB;
    reg [19:0] logical_word;
    wire [19:0] physical_word;
    wire valid;
    integer i;
    reg [19:0] expected;
    Asset_Address_Map dut
    (
        .logical_word(logical_word),
        .physical_word(physical_word),.valid(valid)
    );
    initial
    begin
        logical_word=20'd0;
        for(i=0;i<768282;i=i+1)
        begin
            logical_word=i;
            expected=(i<393216) ? (20'h20000+i) :
                                      (20'hA0000+(i-393216));
            #1;
            if (!valid || physical_word !== expected)
                $fatal(1,"V530 map mismatch logical=%0d phys=%h expected=%h",i,physical_word,expected);
            if (!((physical_word>=20'h20000 && physical_word<=20'h7FFFF) ||
                  (physical_word>=20'hA0000 && physical_word<=20'hFFFFF)))
                $fatal(1,"V530 framebuffer alias logical=%0d phys=%h",i,physical_word);
            if (i==393215 && physical_word !== 20'h7FFFF)
                $fatal(1,"V530 map bank0 end incorrect");
            if (i==393216 && physical_word !== 20'hA0000)
                $fatal(1,"V530 map bank1 start incorrect");
        end
        logical_word=20'hC0000;
        #1;
        if (valid) $fatal(1,"V530 map accepted invalid offset");
        $display("PASS_ASSET_MAP boundary=OK no_framebuffer_alias=OK");
        $stop;
    end
endmodule
