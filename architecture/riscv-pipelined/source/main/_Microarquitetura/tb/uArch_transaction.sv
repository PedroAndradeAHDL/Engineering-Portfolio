class uArch_transaction extends uvm_sequence_item;

    `uvm_object_utils(uArch_transaction)

    // instrução observada
    logic [31:0] instruction;

    // writeback da CPU
    logic [31:0] Mux_WB_Out;

    function new(string name = "uArch_transaction");

        super.new(name);

    endfunction

    // debug
    function string convert2string();

        return $sformatf(
            "INSTR=%h WB=%h",
            instruction,
            Mux_WB_Out
        );

    endfunction

endclass