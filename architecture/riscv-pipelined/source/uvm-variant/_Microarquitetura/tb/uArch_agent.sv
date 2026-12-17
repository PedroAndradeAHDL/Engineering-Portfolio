class uArch_agent extends uvm_agent;

    `uvm_component_utils(uArch_agent)

    // Componentes do agent (mantidos por motivo acadêmico)
    uArch_sequencer seqr;
    uArch_driver    drv;
    uArch_monitor   mon;

    // Interface virtual
    virtual uArch_if vif;

    function new(string name = "uArch_agent",
                 uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        // interface
        if (!uvm_config_db#(virtual uArch_if)::get(this, "", "vif", vif))
            `uvm_fatal("AGENT", "Interface virtual nao encontrada")

        // cria tudo (estrutura completa mantida)
        seqr = uArch_sequencer::type_id::create("seqr", this);
        drv  = uArch_driver   ::type_id::create("drv",  this);
        mon  = uArch_monitor  ::type_id::create("mon",  this);

        // passa interface
        uvm_config_db#(virtual uArch_if)::set(this, "drv", "vif", vif);
        uvm_config_db#(virtual uArch_if)::set(this, "mon", "vif", vif);

    endfunction

    function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        // conexão estrutural (mantida)
        drv.seq_item_port.connect(seqr.seq_item_export);

    endfunction

endclass
