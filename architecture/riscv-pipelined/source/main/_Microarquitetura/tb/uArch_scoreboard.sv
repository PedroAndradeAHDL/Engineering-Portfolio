class uArch_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(uArch_scoreboard)

    uvm_analysis_imp #(uArch_transaction,
                       uArch_scoreboard) analysis_export;

    uA_GoldenModel gm;

    int total_checks;
    int total_matches;
    int total_mismatches;
    int total_ignored;

    function new(string name = "uArch_scoreboard",
                 uvm_component parent);

        super.new(name, parent);

        analysis_export = new("analysis_export", this);

        gm = new();

        total_checks     = 0;
        total_matches    = 0;
        total_mismatches = 0;
        total_ignored    = 0;

    endfunction

    function void write(uArch_transaction tr);

        logic [31:0] expected_wb;
        logic [31:0] got_wb;

        if ($isunknown(tr.instruction))
            return;

        if ($isunknown(tr.Mux_WB_Out))
            return;

        got_wb = tr.Mux_WB_Out;

        expected_wb = gm.execute(tr.instruction);

        if(expected_wb == 32'hDEADBEEF)
        begin
            total_ignored++;
            return;
        end

        total_checks++;

        if(expected_wb !== got_wb)
        begin

            total_mismatches++;

            `uvm_error(
                "SCOREBOARD",
                $sformatf(
                    "MISMATCH! INSTR=%h EXPECTED=%h GOT=%h",
                    tr.instruction,
                    expected_wb,
                    got_wb
                )
            );

        end
        else
        begin

            total_matches++;

            `uvm_info(
                "SCOREBOARD",
                $sformatf(
                    "MATCH OK | INSTR=%h | WB=%h",
                    tr.instruction,
                    got_wb
                ),
                UVM_LOW
            );

        end

    endfunction


    function void report_phase(uvm_phase phase);

        real score;

        if(total_checks == 0)
            score = 0.0;
        else
            score =
                (100.0 * total_matches) /
                total_checks;

        $display("");
        $display("=======================================================");
        $display("               uArch SCOREBOARD REPORT");
        $display("=======================================================");
        $display("");
        $display("  Comparacoes executadas : %0d", total_checks);
        $display("  Matches               : %0d", total_matches);
        $display("  Mismatches            : %0d", total_mismatches);
        $display("  Instrucoes ignoradas  : %0d", total_ignored);
        $display("");
        $display("  Taxa de validacao     : %0.2f %%", score);
        $display("");

        if(score == 100.0)
        begin
            $display("  STATUS : PASS");
            $display("  Golden Model e DUT estao consistentes.");
        end
        else
        begin
            $display("  STATUS : FAIL");
            $display("  Divergencias encontradas.");
        end

        $display("");
        $display("  Observacoes:");
        $display("   - Instrucoes SW/SB/SH e FSW nao possuem WriteBack.");
        $display("   - Branches nao sao considerados na validacao.");
        $display("   - Apenas operacoes com efeito no WB sao comparadas.");
        $display("");
        $display("=======================================================");
        $display("");

    endfunction

endclass