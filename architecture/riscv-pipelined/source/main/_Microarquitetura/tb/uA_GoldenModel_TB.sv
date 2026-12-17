module uA_GoldenModel_TB();

    uA_GoldenModel DUT;

    logic [31:0] instruction;
    logic [31:0] Mux_WB_Out;

    reg [31:0] uA_Program [0:73];

    integer cnt;
    integer i;

    initial
    begin

        DUT = new();

        cnt = 0;

        // carregar programa
            // Programa
            uA_Program[0]  = 32'h00012137;
            uA_Program[1]  = 32'h00000013;
            uA_Program[2]  = 32'h00000013;

            uA_Program[3]  = 32'h99a10113;
            uA_Program[4]  = 32'h00000013;
            uA_Program[5]  = 32'h00000013;

            uA_Program[6]  = 32'h00202023;
            uA_Program[7]  = 32'h00000013;
            uA_Program[8]  = 32'h00000013;

            uA_Program[9]  = 32'h00028137;
            uA_Program[10] = 32'h00000013;
            uA_Program[11] = 32'h00000013;

            uA_Program[12] = 32'h00202223;
            uA_Program[13] = 32'h00000013;
            uA_Program[14] = 32'h00000013;

            uA_Program[15] = 32'hfffc4137;
            uA_Program[16] = 32'h00000013;
            uA_Program[17] = 32'h00000013;

            uA_Program[18] = 32'h00202423;
            uA_Program[19] = 32'h00000013;
            uA_Program[20] = 32'h00000013;

            uA_Program[21] = 32'h00042137;
            uA_Program[22] = 32'h00000013;
            uA_Program[23] = 32'h00000013;

            uA_Program[24] = 32'h00202623;
            uA_Program[25] = 32'h00000013;
            uA_Program[26] = 32'h00000013;

            uA_Program[27] = 32'h00000113;
            uA_Program[28] = 32'h00000013;
            uA_Program[29] = 32'h00000013;

            uA_Program[30] = 32'h00202823;
            uA_Program[31] = 32'h00000013;
            uA_Program[32] = 32'h00000013;

            uA_Program[33] = 32'h00202a23;
            uA_Program[34] = 32'h00000013;
            uA_Program[35] = 32'h00000013;

            uA_Program[36] = 32'h00000293;
            uA_Program[37] = 32'h0002a303;
            uA_Program[38] = 32'hd00370d3;
            uA_Program[39] = 32'h00400293;
            uA_Program[40] = 32'h0002a383;
            uA_Program[41] = 32'hd003f153;
            uA_Program[42] = 32'h00800293;
            uA_Program[43] = 32'h0002ae03;
            uA_Program[44] = 32'hd00e71d3;
            uA_Program[45] = 32'h00c00293;
            uA_Program[46] = 32'h00000293;
            uA_Program[47] = 32'h0002a303;
            uA_Program[48] = 32'hd00370d3;
            uA_Program[49] = 32'h00400293;
            uA_Program[50] = 32'h0002a383;
            uA_Program[51] = 32'hd003f153;
            uA_Program[52] = 32'h00800293;
            uA_Program[53] = 32'h0002ae03;
            uA_Program[54] = 32'hd00e71d3;
            uA_Program[55] = 32'h00c00293;
            uA_Program[56] = 32'h0002ae83;
            uA_Program[57] = 32'hd00ef253;
            uA_Program[58] = 32'h37800537;
            uA_Program[59] = 32'hf00504d3;
            uA_Program[60] = 32'h1090f0d3;
            uA_Program[61] = 32'h10917153;
            uA_Program[62] = 32'h1091f1d3;
            uA_Program[63] = 32'h10927253;
            uA_Program[64] = 32'h0020f2d3;
            uA_Program[65] = 32'h0032f353;
            uA_Program[66] = 32'h004373d3;
            uA_Program[67] = 32'h01000293;
            uA_Program[68] = 32'h0072a027;
            uA_Program[69] = 32'hc003f4d3;
            uA_Program[70] = 32'h01400293;
            uA_Program[71] = 32'h0092a023;
            uA_Program[72] = 32'h00000063;
            uA_Program[73] = 32'hFFF00063;

        // executa programa

        for(i = 0; i <= 73; i = i + 1)
        begin

            instruction = uA_Program[i];

            Mux_WB_Out =
                DUT.execute(
                    instruction
                );

            case(cnt)

                0:
                begin
                    if(Mux_WB_Out == 32'h0001199A)
                    begin
                        cnt = 1;
                        $display("%h", Mux_WB_Out);
                    end
                end

                1:
                begin
                    if(Mux_WB_Out == 32'h478CCD00)
                    begin
                        cnt = 2;
                        $display("%h", Mux_WB_Out);
                    end
                end

                2:
                begin
                    if(Mux_WB_Out == 32'h00028000)
                    begin
                        cnt = 3;
                        $display("%h", Mux_WB_Out);
                    end
                end

                3:
                begin
                    if(Mux_WB_Out == 32'h48200000)
                    begin
                        cnt = 4;
                        $display("%h", Mux_WB_Out);
                    end
                end

                4:
                begin
                    if(Mux_WB_Out == 32'hFFFC4000)
                    begin
                        cnt = 5;
                        $display("%h", Mux_WB_Out);
                    end
                end

                5:
                begin
                    if(Mux_WB_Out == 32'hC8700000)
                    begin
                        cnt = 6;
                        $display("%h", Mux_WB_Out);
                    end
                end

                6:
                begin
                    if(Mux_WB_Out == 32'h00042000)
                    begin
                        cnt = 7;
                        $display("%h", Mux_WB_Out);
                    end
                end

                7:
                begin
                    if(Mux_WB_Out == 32'h48840000)
                    begin
                        cnt = 8;
                        $display("%h", Mux_WB_Out);
                    end
                end

                8:
                begin
                    if(Mux_WB_Out == 32'h37800000)
                    begin
                        cnt = 9;
                        $display("%h", Mux_WB_Out);
                    end
                end

                9:
                begin
                    if(Mux_WB_Out == 32'h3F8CCD00)
                    begin
                        cnt = 10;
                        $display("%h", Mux_WB_Out);
                    end
                end

                10:
                begin
                    if(Mux_WB_Out == 32'h40200000)
                    begin
                        cnt = 11;
                        $display("%h", Mux_WB_Out);
                    end
                end

                11:
                begin
                    if(Mux_WB_Out == 32'hC0700000)
                    begin
                        cnt = 12;
                        $display("%h", Mux_WB_Out);
                    end
                end

                12:
                begin
                    if(Mux_WB_Out == 32'h40840000)
                    begin
                        cnt = 13;
                        $display("%h", Mux_WB_Out);
                    end
                end

                13:
                begin
                    if(Mux_WB_Out == 32'h40666680)
                    begin
                        cnt = 14;
                        $display("%h", Mux_WB_Out);
                    end
                end

                14:
                begin
                    if(Mux_WB_Out == 32'hBE199800)
                    begin
                        cnt = 15;
                        $display("%h", Mux_WB_Out);
                    end
                end

                15:
                begin
                    if(Mux_WB_Out == 32'h407E6680)
                    begin
                        cnt = 16;
                        $display("%h", Mux_WB_Out);
                    end
                end

                16:
                begin
                    if(Mux_WB_Out == 32'h00000003)
                    begin
                        cnt = 17;
                        $display("%h", Mux_WB_Out);
                    end
                end

            endcase

        end

        if(cnt == 17)
        begin
            $display("====================================");
            $display("TESTE PASSOU");
            $display("====================================");
        end
        else
        begin
            $display("====================================");
            $display("TESTE FALHOU");
            $display("cnt = %0d", cnt);
            $display("====================================");
        end

        $finish;

    end

endmodule