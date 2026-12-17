package uArch_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // Golden Model
    `include "uA_GoldenModel.sv"

    // Transaction
    `include "uArch_transaction.sv"
    `include "uArch_boot_transaction.sv"

    // Sequencer
    `include "uArch_sequencer.sv"

    // Sequence
    `include "uArch_sequence.sv"
    `include "uArch_boot_sequence.sv"

    // Driver
    `include "uArch_driver.sv"

    // Monitor
    `include "uArch_monitor.sv"

    // Agent
    `include "uArch_agent.sv"

    // Scoreboard
    `include "uArch_scoreboard.sv"

    // Environment
    `include "uArch_env.sv"

    // Test
    `include "uArch_test.sv"

endpackage
