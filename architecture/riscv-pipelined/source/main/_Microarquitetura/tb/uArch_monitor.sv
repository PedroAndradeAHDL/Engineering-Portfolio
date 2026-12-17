class uArch_monitor extends uvm_monitor;

    `uvm_component_utils(uArch_monitor)

    virtual uArch_if vif;

    uvm_analysis_port #(uArch_transaction) ap;

    function new(string name = "uArch_monitor",
                 uvm_component parent);

        super.new(name, parent);

        ap = new("ap", this);

    endfunction

    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual uArch_if)::get(this,
                                                   "",
                                                   "vif",
                                                   vif))
        begin
            `uvm_fatal("MON",
                       "Interface virtual não encontrada")
        end

    endfunction

    task run_phase(uvm_phase phase);

        uArch_transaction tr;

        forever
        begin

            @(posedge vif.clkIn);

            tr = uArch_transaction::type_id::create("tr");

            tr.Mux_WB_Out = vif.Mux_WB_Out;
            tr.instruction = vif.instruction_in_WB;
         /*   $display("[MON] t=%0t instr=%h wb=%h rst=%b WE=%b",
                    $time,
                    tr.instruction,
                    tr.Mux_WB_Out,
                    vif.rst,
                    vif.WE_MemProg);*/

            ap.write(tr);

            /*
            `uvm_info("MON",
                $sformatf(
                    "INSTR=%h WB=%h",
                    tr.instruction,
                    tr.Mux_WB_Out
                ),
                UVM_LOW)
            */

        end

    endtask

endclass