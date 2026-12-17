class uArch_driver extends uvm_driver #(uArch_boot_transaction);
    `uvm_component_utils(uArch_driver)

    virtual uArch_if vif;

    function new(string name = "uArch_driver",
                 uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual uArch_if)::get(this, "", "vif", vif))
            `uvm_fatal("DRV", "Interface virtual não encontrada")

    endfunction

    task run_phase(uvm_phase phase);

        uArch_boot_transaction tr;

        forever begin

            seq_item_port.get_next_item(tr);

            vif.ADDR_Inst  = tr.addr;
            vif.Instrucoes = tr.data;
            //vif.WE_MemProg = tr.we;

            @(posedge vif.clk_load);

            seq_item_port.item_done();

        end

    endtask

endclass
