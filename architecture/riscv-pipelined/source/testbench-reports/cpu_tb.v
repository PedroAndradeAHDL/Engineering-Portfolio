module cpu_tb();

    reg clk;
    reg Habclk;
    reg rst;
    reg clk_load; // clk de carregamento de memoria 

    // controle externo da memoria de programa
    reg [31:0] ADDR_Inst;
    reg [31:0] Instrucoes;
    reg WE_MemProg;

    reg [31:0] ADDR_Data;
    
    wire [31:0] Mux_WB_Out;

    integer cnt;

    cpu DUT
    (
        .clkIn(clk),
        .Habclk(Habclk),
        .rst(rst),
        .Mux_WB_Out(Mux_WB_Out),

        .clk_load(clk_load),
        .ADDR_Inst(ADDR_Inst),
        .Instrucoes(Instrucoes),
        .WE_MemProg(WE_MemProg)
    );

    // carregamento das memorias

    // deabilitando o clock do sistema 
    initial Habclk = 0;

    // criando clock de carregamento de dados
    initial clk_load = 0;
    always #5 clk_load = ~clk_load;

    integer i;
    reg [31:0] program [0:73];

    // carregando a memoria de programa
    initial
        begin
            WE_MemProg = 1;

            // Programa
            program[0]  = 32'h00012137;
            program[1]  = 32'h00000013;
            program[2]  = 32'h00000013;

            program[3]  = 32'h99a10113;
            program[4]  = 32'h00000013;
            program[5]  = 32'h00000013;

            program[6]  = 32'h00202023;
            program[7]  = 32'h00000013;
            program[8]  = 32'h00000013;

            program[9]  = 32'h00028137;
            program[10] = 32'h00000013;
            program[11] = 32'h00000013;

            program[12] = 32'h00202223;
            program[13] = 32'h00000013;
            program[14] = 32'h00000013;

            program[15] = 32'hfffc4137;
            program[16] = 32'h00000013;
            program[17] = 32'h00000013;

            program[18] = 32'h00202423;
            program[19] = 32'h00000013;
            program[20] = 32'h00000013;

            program[21] = 32'h00042137;
            program[22] = 32'h00000013;
            program[23] = 32'h00000013;

            program[24] = 32'h00202623;
            program[25] = 32'h00000013;
            program[26] = 32'h00000013;

            program[27] = 32'h00000113;
            program[28] = 32'h00000013;
            program[29] = 32'h00000013;

            program[30] = 32'h00202823;
            program[31] = 32'h00000013;
            program[32] = 32'h00000013;

            program[33] = 32'h00202a23;
            program[34] = 32'h00000013;
            program[35] = 32'h00000013;

            program[36] = 32'h00000293;
            program[37] = 32'h0002a303;
            program[38] = 32'hd00370d3;
            program[39] = 32'h00400293;
            program[40] = 32'h0002a383;
            program[41] = 32'hd003f153;
            program[42] = 32'h00800293;
            program[43] = 32'h0002ae03;
            program[44] = 32'hd00e71d3;
            program[45] = 32'h00c00293;
            program[46] = 32'h00000293;
            program[47] = 32'h0002a303;
            program[48] = 32'hd00370d3;
            program[49] = 32'h00400293;
            program[50] = 32'h0002a383;
            program[51] = 32'hd003f153;
            program[52] = 32'h00800293;
            program[53] = 32'h0002ae03;
            program[54] = 32'hd00e71d3;
            program[55] = 32'h00c00293;
            program[56] = 32'h0002ae83;
            program[57] = 32'hd00ef253;
            program[58] = 32'h37800537;
            program[59] = 32'hf00504d3;
            program[60] = 32'h1090f0d3;
            program[61] = 32'h10917153;
            program[62] = 32'h1091f1d3;
            program[63] = 32'h10927253;
            program[64] = 32'h0020f2d3;
            program[65] = 32'h0032f353;
            program[66] = 32'h004373d3;
            program[67] = 32'h01000293;
            program[68] = 32'h0072a027;
            program[69] = 32'hc003f4d3;
            program[70] = 32'h01400293;
            program[71] = 32'h0092a023;
            program[72] = 32'h00000063;
            program[73] = 32'hFFF00063;


            for(i = 0; i < 74; i = i + 1)
                begin
                    ADDR_Inst = i * 4;
                    Instrucoes = program[i];

                    @(posedge clk_load);
                end
            WE_MemProg = 0;

            #50;
            
            // iniciando teste do sistema apos o carregamento das memorias
            Habclk = 1;
        end














    // simulação do sistema

    initial clk = 0;
    always #5 clk = ~clk;

    initial
    begin
        rst = 0;
        #20;
        rst = 1;

        cnt = 0;

        repeat(200)@(posedge clk);

        $display("Teste finalizado com ERRO");
        $stop;
    end

    

    // debug
    always @(posedge clk)
        begin
            case(cnt)
                0:  if (Mux_WB_Out == 32'h0001199A) begin cnt <= 1;  $display("%h", Mux_WB_Out); end
                1:  if (Mux_WB_Out == 32'h478CCD00) begin cnt <= 2;  $display("%h", Mux_WB_Out); end
                2:  if (Mux_WB_Out == 32'h00028000) begin cnt <= 3;  $display("%h", Mux_WB_Out); end
                3:  if (Mux_WB_Out == 32'h48200000) begin cnt <= 4;  $display("%h", Mux_WB_Out); end
                4:  if (Mux_WB_Out == 32'hFFFC4000) begin cnt <= 5;  $display("%h", Mux_WB_Out); end
                5:  if (Mux_WB_Out == 32'hC8700000) begin cnt <= 6;  $display("%h", Mux_WB_Out); end
                6:  if (Mux_WB_Out == 32'h00042000) begin cnt <= 7;  $display("%h", Mux_WB_Out); end
                7:  if (Mux_WB_Out == 32'h48840000) begin cnt <= 8;  $display("%h", Mux_WB_Out); end
                8:  if (Mux_WB_Out == 32'h37800000) begin cnt <= 9;  $display("%h", Mux_WB_Out); end
                9:  if (Mux_WB_Out == 32'h3F8CCD00) begin cnt <= 10; $display("%h", Mux_WB_Out); end
                10: if (Mux_WB_Out == 32'h40200000) begin cnt <= 11; $display("%h", Mux_WB_Out); end
                11: if (Mux_WB_Out == 32'hC0700000) begin cnt <= 12; $display("%h", Mux_WB_Out); end
                12: if (Mux_WB_Out == 32'h40840000) begin cnt <= 13; $display("%h", Mux_WB_Out); end
                13: if (Mux_WB_Out == 32'h40666680) begin cnt <= 14; $display("%h", Mux_WB_Out); end
                14: if (Mux_WB_Out == 32'hBE199800) begin cnt <= 15; $display("%h", Mux_WB_Out); end
                15: if (Mux_WB_Out == 32'h407E6680) begin cnt <= 16; $display("%h", Mux_WB_Out); end
                16: if (Mux_WB_Out == 32'h00000003) begin cnt <= 17; $display("%h", Mux_WB_Out); end
            endcase

            if(cnt == 17)
                begin
                    $display("Teste finalizado. Programa rodou com sucesso :)");
                    $stop;
                end
        end

endmodule