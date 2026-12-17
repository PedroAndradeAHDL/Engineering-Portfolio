class uArch_boot_sequence extends uvm_sequence #(uArch_boot_transaction);

    `uvm_object_utils(uArch_boot_sequence)

    logic [31:0] uAprogram [0:74];

    function void pre_randomize();
        // (opcional) não precisa, mas pode organizar aqui
    endfunction

    virtual task body();

        uArch_boot_transaction tr;

        // inicializa programa
 	    	uAprogram[0]  = 32'h00012137;
            uAprogram[1]  = 32'h00012137;
            uAprogram[2]  = 32'h00000013;
            uAprogram[3]  = 32'h00000013;

            uAprogram[4]  = 32'h99a10113;
            uAprogram[5]  = 32'h00000013;
            uAprogram[6]  = 32'h00000013;

            uAprogram[7]  = 32'h00202023;
            uAprogram[8]  = 32'h00000013;
            uAprogram[9]  = 32'h00000013;

            uAprogram[10]  = 32'h00028137;
            uAprogram[11] = 32'h00000013;
            uAprogram[12] = 32'h00000013;

            uAprogram[13] = 32'h00202223;
            uAprogram[14] = 32'h00000013;
            uAprogram[15] = 32'h00000013;

            uAprogram[16] = 32'hfffc4137;
            uAprogram[17] = 32'h00000013;
            uAprogram[18] = 32'h00000013;

            uAprogram[19] = 32'h00202423;
            uAprogram[20] = 32'h00000013;
            uAprogram[21] = 32'h00000013;

            uAprogram[22] = 32'h00042137;
            uAprogram[23] = 32'h00000013;
            uAprogram[24] = 32'h00000013;

            uAprogram[25] = 32'h00202623;
            uAprogram[26] = 32'h00000013;
            uAprogram[27] = 32'h00000013;

            uAprogram[28] = 32'h00000113;
            uAprogram[29] = 32'h00000013;
            uAprogram[30] = 32'h00000013;

            uAprogram[31] = 32'h00202823;
            uAprogram[32] = 32'h00000013;
            uAprogram[33] = 32'h00000013;

            uAprogram[34] = 32'h00202a23;
            uAprogram[35] = 32'h00000013;
            uAprogram[36] = 32'h00000013;

            uAprogram[37] = 32'h00000293;
            uAprogram[38] = 32'h0002a303;
            uAprogram[39] = 32'hd00370d3;
            uAprogram[40] = 32'h00400293;
            uAprogram[41] = 32'h0002a383;
            uAprogram[42] = 32'hd003f153;
            uAprogram[43] = 32'h00800293;
            uAprogram[44] = 32'h0002ae03;
            uAprogram[45] = 32'hd00e71d3;
            uAprogram[46] = 32'h00c00293;
            uAprogram[47] = 32'h00000293;
            uAprogram[48] = 32'h0002a303;
            uAprogram[49] = 32'hd00370d3;
            uAprogram[50] = 32'h00400293;
            uAprogram[51] = 32'h0002a383;
            uAprogram[52] = 32'hd003f153;
            uAprogram[53] = 32'h00800293;
            uAprogram[54] = 32'h0002ae03;
            uAprogram[55] = 32'hd00e71d3;
            uAprogram[56] = 32'h00c00293;
            uAprogram[57] = 32'h0002ae83;
            uAprogram[58] = 32'hd00ef253;
            uAprogram[59] = 32'h37800537;
            uAprogram[60] = 32'hf00504d3;
            uAprogram[61] = 32'h1090f0d3;
            uAprogram[62] = 32'h10917153;
            uAprogram[63] = 32'h1091f1d3;
            uAprogram[64] = 32'h10927253;
            uAprogram[65] = 32'h0020f2d3;
            uAprogram[66] = 32'h0032f353;
            uAprogram[67] = 32'h004373d3;
            uAprogram[68] = 32'h01000293;
            uAprogram[69] = 32'h0072a027;
            uAprogram[70] = 32'hc003f4d3;
            uAprogram[71] = 32'h01400293;
            uAprogram[72] = 32'h0092a023;
            uAprogram[73] = 32'h00000063;
            uAprogram[74] = 32'hFFF00063;

        //tr.we   = 1;

        for (int i = 0; i < 75; i++) begin

            tr = uArch_boot_transaction::type_id::create("tr");

            start_item(tr);

            tr.addr = i * 4;
            tr.data = uAprogram[i];
            

            finish_item(tr);

        end

    endtask

endclass