class uArch_boot_transaction extends uvm_sequence_item;

    `uvm_object_utils(uArch_boot_transaction)

    rand logic [31:0] addr;
    rand logic [31:0] data;
    rand bit          we;

    function new(string name = "uArch_boot_transaction");
        super.new(name);
    endfunction

endclass