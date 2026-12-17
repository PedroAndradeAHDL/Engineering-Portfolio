class uArch_transaction extends uvm_sequence_item;

    `uvm_object_utils(uArch_transaction)

    // writeback da CPU
    logic [31:0] Mux_WB_Out;

    function new(string name = "uArch_transaction");
        super.new(name);
    endfunction

    // debug
    function string convert2string();
        return $sformatf("WB=%h", Mux_WB_Out);
    endfunction

endclass
