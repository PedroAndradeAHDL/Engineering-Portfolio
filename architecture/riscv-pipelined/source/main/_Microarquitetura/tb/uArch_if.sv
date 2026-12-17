interface uArch_if;

    // ----------------------
    // CLOCK / RESET
    // ----------------------
    logic clkIn;
    logic Habclk;
    logic clk_load;
    logic rst;

    // ----------------------
    // MEMÓRIA DE PROGRAMA
    // ----------------------
    logic [31:0] ADDR_Inst;
    logic [31:0] Instrucoes;
    logic        WE_MemProg;

    // ----------------------
    // WRITEBACK (OBSERVAÇÃO)
    // ----------------------
    logic [31:0] Mux_WB_Out;
    logic [31:0] instruction_in_WB;

endinterface
