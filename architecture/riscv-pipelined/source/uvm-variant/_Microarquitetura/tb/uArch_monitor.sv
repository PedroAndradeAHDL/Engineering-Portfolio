class uArch_monitor extends uvm_monitor;

    `uvm_component_utils(uArch_monitor)

    // Interface virtual
    virtual uArch_if vif;

    // Analysis port
    uvm_analysis_port #(uArch_transaction) ap;

    function new(string name = "uArch_monitor",
                 uvm_component parent);

        super.new(name, parent);
        ap = new("ap", this);

    endfunction

    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db#(virtual uArch_if)::get(this, "", "vif", vif))
            `uvm_fatal("MON", "Interface virtual não encontrada")

    endfunction

    task run_phase(uvm_phase phase);

        uArch_transaction tr;

        forever begin

            // sincroniza com clock da CPU
            @(posedge vif.clkIn);

            // cria transação
            tr = uArch_transaction::type_id::create("tr");

            // captura writeback da CPU
            tr.Mux_WB_Out = vif.Mux_WB_Out;

            // envia pro scoreboard
            ap.write(tr);

            // debug opcional
           // `uvm_info("MON",
             //   $sformatf("WB=%h", tr.Mux_WB_Out),
               // UVM_LOW)

        end

    endtask

endclass
