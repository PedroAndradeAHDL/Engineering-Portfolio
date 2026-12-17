// tb/uArch_sequencer.sv
class uArch_sequencer extends uvm_sequencer #(uArch_boot_transaction);
  `uvm_component_utils(uArch_sequencer)

  function new(string name = "uArch_sequencer", uvm_component parent);
    super.new(name, parent);
  endfunction

endclass
