class uArch_test extends uvm_test;

    `uvm_component_utils(uArch_test)

    uArch_env env;
    virtual uArch_if vif;

    function new(string name = "uArch_test", uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        env = uArch_env::type_id::create("env", this);

        if (!uvm_config_db#(virtual uArch_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface não conectada")

    endfunction

    virtual task run_phase(uvm_phase phase);

        uArch_boot_sequence boot_seq;
        uArch_sequence seq;

        phase.raise_objection(this);

        // reset controlado aqui
        vif.rst = 1;
        repeat(2) @(posedge vif.clkIn);
        vif.rst = 0;
        repeat(2) @(posedge vif.clkIn);
        vif.rst = 1;
        vif.Habclk = 0;
        vif.WE_MemProg = 1;

        // BOOT via UVM
        boot_seq = uArch_boot_sequence::type_id::create("boot_seq");
        boot_seq.start(env.agent.seqr);

        vif.WE_MemProg = 0;
        vif.Habclk = 1;

        // execução normal
        //seq = uArch_sequence::type_id::create("seq");
        //seq.start(env.agent.seqr);

        repeat (200) @(posedge vif.clkIn);

        phase.drop_objection(this);

    endtask

endclass
