module top_tb;

    import uvm_pkg::*;
    import uArch_pkg::*;

    // Interface
    uArch_if vif();

    // DUT (CPU)
    cpu dut
    (
        .clkIn      (vif.clkIn),
        .Habclk     (vif.Habclk),
        .clk_load   (vif.clk_load),
        .rst        (vif.rst),

        .ADDR_Inst  (vif.ADDR_Inst),
        .Instrucoes (vif.Instrucoes),
        .WE_MemProg (vif.WE_MemProg),

        .Mux_WB_Out (vif.Mux_WB_Out),
        .instruction_in_WB (vif.instruction_in_WB)
    );

    // ----------------------
    // CLOCK
    // ----------------------
    initial begin
        vif.clkIn = 0;
        forever #5 vif.clkIn = ~vif.clkIn;
    end

    // clock de load de memória
    initial begin
        vif.clk_load = 0;
        forever #5 vif.clk_load = ~vif.clk_load;
    end

    // UVM START
    initial begin

        uvm_config_db#(virtual uArch_if)::set(
            null,
            "*",
            "vif",
            vif
        );

        run_test("uArch_test");

    end

endmodule
