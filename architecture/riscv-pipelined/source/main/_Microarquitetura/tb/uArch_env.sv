class uArch_env extends uvm_env;

    `uvm_component_utils(uArch_env)

    // Componentes do ambiente
    uArch_agent      agent;
    uArch_scoreboard sb;

    // Construtor
    function new(string name = "uArch_env",
                 uvm_component parent);

        super.new(name, parent);

    endfunction

    // build_phase
    function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        agent = uArch_agent::type_id::create("agent", this);
        sb    = uArch_scoreboard::type_id::create("sb", this);

    endfunction

    // connect_phase
    function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        // Monitor -> Scoreboard
        agent.mon.ap.connect(sb.analysis_export);

    endfunction

endclass
