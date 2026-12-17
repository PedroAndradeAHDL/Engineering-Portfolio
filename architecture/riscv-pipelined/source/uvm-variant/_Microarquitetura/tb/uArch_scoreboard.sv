class uArch_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(uArch_scoreboard)

    uvm_analysis_imp #(uArch_transaction,
                       uArch_scoreboard) analysis_export;

    int cnt;

    logic [31:0] expected [0:16];

    function new(string name = "uArch_scoreboard",
                 uvm_component parent);

        super.new(name, parent);

        analysis_export = new("analysis_export", this);

        cnt = 0;

        expected[0]  = 32'h0001199A;
        expected[1]  = 32'h478CCD00;
        expected[2]  = 32'h00028000;
        expected[3]  = 32'h48200000;
        expected[4]  = 32'hFFFC4000;
        expected[5]  = 32'hC8700000;
        expected[6]  = 32'h00042000;
        expected[7]  = 32'h48840000;
        expected[8]  = 32'h37800000;
        expected[9]  = 32'h3F8CCD00;
        expected[10] = 32'h40200000;
        expected[11] = 32'hC0700000;
        expected[12] = 32'h40840000;
        expected[13] = 32'h40666680;
        expected[14] = 32'hBE199800;
        expected[15] = 32'h407E6680;
        expected[16] = 32'h00000003;

    endfunction

	function void write(uArch_transaction tr);

	    logic [31:0] got;

	    got = tr.Mux_WB_Out;

	    if (cnt >= 17)
		return;

	    if (got == expected[cnt]) begin

		`uvm_info("SCOREBOARD",
		    $sformatf("MATCH OK[%0d]: %h", cnt, got),
		    UVM_NONE)

		cnt++;

		if (cnt == 17) begin
		    $display("====================================");
		    $display("TESTE FINALIZADO COM SUCESSO :)");
		    $display("====================================");
		end

	    end

	endfunction

endclass
